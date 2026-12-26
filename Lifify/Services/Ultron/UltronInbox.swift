import Foundation
import LififyCore
import LififyHealth
import SwiftData

/// Where the entries come from: the folder `Eingang`, or a stand-in in tests.
@MainActor
protocol UltronInboxSource {
    /// The names of the files that can be read, like `<id>.box`.
    func files() -> [String]
    /// The bytes of a file, or nil.
    func read(_ name: String) -> Data?
    /// Deletes a file.
    func remove(_ name: String)
}

/// What one check of the inbox did.
struct UltronInboxResult: Equatable {
    var applied = 0
    var refused = 0
    var unreadable = 0
    /// The sentences of the applied entries, for the notice.
    var messages: [String] = []
}

/// Takes the entries Ultron left in `Eingang`.
///
/// Per file, in the order of the names: open it; skip an id that was handled before (only delete the file);
/// refuse an entry older than 30 days; remember the id; carry the action out; record the result; delete the file.
/// The id is remembered before the change, so a crash in between loses one entry but never books it twice.
@MainActor
enum UltronInbox {
    /// How old an entry may be.
    static let maxAgeDays = 30

    @discardableResult
    static func process(
        source: UltronInboxSource,
        code: String,
        actions: UltronActions,
        now: Date = .now
    ) -> UltronInboxResult {
        var result = UltronInboxResult()
        for name in source.files().sorted() {
            guard let data = source.read(name),
                  let entry = try? UltronFiles.openEntry(data, code: code, fileID: String(name.dropLast(".box".count))) else {
                result.unreadable += 1
                continue
            }
            if UltronDoneStore.isHandled(entry.id) {
                source.remove(name)
                continue
            }
            UltronDoneStore.markHandled(entry.id, now: now)
            do {
                guard now.timeIntervalSince1970 - Double(entry.created) <= Double(maxAgeDays) * 86_400 else {
                    throw UltronRejection(message: Strings.General.ultronRefusedTooOld)
                }
                let outcome = try actions.apply(entry)
                UltronDoneStore.record(UltronDone(id: entry.id, ok: true, message: outcome.message))
                UltronNoticeStore.add(UltronNotice(id: entry.id, message: outcome.message, lockedMessage: outcome.lockedMessage, undo: outcome.undo, created: now))
                result.applied += 1
                result.messages.append(outcome.message)
            } catch let rejection as UltronRejection {
                UltronDoneStore.record(UltronDone(id: entry.id, ok: false, message: rejection.message))
                result.refused += 1
            } catch {
                UltronDoneStore.record(UltronDone(id: entry.id, ok: false, message: Strings.General.ultronRefusedFailed))
                result.refused += 1
            }
            source.remove(name)
        }
        return result
    }

    /// Checks the folder, takes what is there, and writes the state again so Ultron sees the results.
    ///
    /// - Returns: Nil when nothing is connected or nothing is switched on.
    @discardableResult
    static func run(context: ModelContext, now: Date = .now) -> UltronInboxResult? {
        guard UltronSettings.isConnected, let code = UltronSettings.code, !UltronSettings.enabledAreas.isEmpty else { return nil }
        let actions = UltronActions(context: context, now: now, enabled: UltronSettings.enabledAreas, allowsWriting: UltronSettings.allowsWriting)
        let result = process(source: UltronFolderInbox(), code: code, actions: actions, now: now)
        AppDefaults.store.set(result.unreadable, forKey: UltronSettings.unreadableKey)
        if result.applied + result.refused > 0 {
            let sessions = WorkoutStore(fileURL: WorkoutStore.defaultFileURL()).sessions
            UltronWriter.write(context: context, workouts: sessions, now: now)
        }
        return result
    }
}
