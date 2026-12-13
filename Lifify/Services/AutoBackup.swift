import Foundation
import LififyCore
import SwiftData

/// Writes a full backup once a week into a folder the person picked, such as one in iCloud Drive.
///
/// The app has no iCloud entitlement (a free developer team cannot add one), so it keeps a
/// security-scoped bookmark of a folder chosen in the Files picker instead. iCloud Drive then
/// uploads the file like any other. The folder and the last run are device state and stay out of
/// backups, like the other device keys.
@MainActor
enum AutoBackup {
    /// The bookmark of the chosen folder.
    static let folderKey = "lifify.autoBackup.folder"
    /// When the last automatic backup was written.
    static let lastRunKey = "lifify.autoBackup.lastRun"
    /// The reason the last try failed, cleared by the next success.
    static let lastErrorKey = "lifify.autoBackup.lastError"
    /// Days between two automatic backups.
    static let intervalDays = 7
    /// How many automatic files stay in the folder; older ones are removed.
    static let keptFiles = 4
    /// The name start that marks a file as written by this feature.
    static let filePrefix = "Lifify-Auto-"

    /// Whether a folder is chosen.
    static var isEnabled: Bool { AppDefaults.store.data(forKey: folderKey) != nil }

    /// When the last automatic backup was written.
    static var lastRun: Date? { AppDefaults.store.object(forKey: lastRunKey) as? Date }

    /// Whether a backup is due: with a folder, and a week or more after the last one.
    static func isDue(lastRun: Date?, now: Date, hasFolder: Bool) -> Bool {
        guard hasFolder else { return false }
        guard let lastRun else { return true }
        return now.timeIntervalSince(lastRun) >= Double(intervalDays) * 86_400
    }

    /// The file name of a day's automatic backup, such as "Lifify-Auto-2026-12-09.json".
    static func filename(for date: Date) -> String {
        "\(filePrefix)\(date.dayKey).json"
    }

    /// The automatic files to remove so only the newest `keep` stay; other files are never touched.
    static func staleFiles(_ names: [String], keep: Int = keptFiles) -> [String] {
        let own = names.filter { $0.hasPrefix(filePrefix) && $0.hasSuffix(".json") }.sorted(by: >)
        return Array(own.dropFirst(keep))
    }

    /// Remembers the chosen folder; the picker's URL is only readable while its access runs.
    static func choose(folder url: URL) throws {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let bookmark = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
        AppDefaults.store.set(bookmark, forKey: folderKey)
        AppDefaults.store.removeObject(forKey: lastErrorKey)
    }

    /// Stops the automatic backup. Files already written stay in the folder.
    static func turnOff() {
        [folderKey, lastRunKey, lastErrorKey].forEach { AppDefaults.store.removeObject(forKey: $0) }
    }

    /// The chosen folder's name, for the settings.
    static func folderName() -> String? {
        resolvedFolder().map { $0.lastPathComponent }
    }

    /// Writes a backup when one is due.
    static func runIfDue(context: ModelContext, workoutSnapshot: @autoclosure () throws -> Data, now: Date = .now) {
        guard isDue(lastRun: lastRun, now: now, hasFolder: isEnabled) else { return }
        run(context: context, workoutSnapshot: workoutSnapshot, now: now)
    }

    /// Writes a full backup into the folder now and removes the oldest automatic files.
    ///
    /// - Parameters:
    ///   - context: The database context.
    ///   - workoutSnapshot: The training and meal file.
    ///   - now: The time of the backup.
    /// - Returns: Whether the file was written; a failure is kept for the settings to show.
    @discardableResult
    static func run(context: ModelContext, workoutSnapshot: () throws -> Data, now: Date = .now) -> Bool {
        do {
            guard let folder = resolvedFolder() else { throw CocoaError(.fileNoSuchFile) }
            let data = try BackupService.exportAll(context: context, scope: .all, workoutSnapshot: try workoutSnapshot())
            try write(data, named: filename(for: now), into: folder)
            AppDefaults.store.set(now, forKey: lastRunKey)
            AppDefaults.store.removeObject(forKey: lastErrorKey)
            return true
        } catch {
            AppDefaults.store.set(error.localizedDescription, forKey: lastErrorKey)
            return false
        }
    }

    /// One word or date on the state, shown at the link on the data page.
    static func shortStatus() -> String {
        guard isEnabled else { return L("Aus", "Off") }
        if AppDefaults.store.string(forKey: lastErrorKey) != nil { return L("Fehler", "Failed") }
        guard let lastRun else { return L("Wartet", "Waiting") }
        return AppDate.numeric(lastRun)
    }

    /// The full state of the automatic backup for its own page: off, the last error, or the last run.
    static func statusText() -> String {
        guard isEnabled else {
            return L("Aus", "Off")
        }
        if let error = AppDefaults.store.string(forKey: lastErrorKey) {
            return L("Letzter Versuch fehlgeschlagen: \(error)", "Last try failed: \(error)")
        }
        guard let lastRun else { return L("Wartet auf die erste Sicherung.", "Waiting for the first backup.") }
        return L("Letzte Sicherung: \(lastRun.formatted(date: .abbreviated, time: .shortened))",
                 "Last backup: \(lastRun.formatted(date: .abbreviated, time: .shortened))")
    }

    /// The folder from the stored bookmark, renewing a stale bookmark on the way.
    private static func resolvedFolder() -> URL? {
        guard let bookmark = AppDefaults.store.data(forKey: folderKey) else { return nil }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) else { return nil }
        if stale { try? choose(folder: url) }
        return url
    }

    /// Writes the file through a file coordinator, as iCloud Drive expects, then prunes old files.
    private static func write(_ data: Data, named name: String, into folder: URL) throws {
        // A folder inside the app's own container needs no scoped access, so a false start is fine.
        let access = folder.startAccessingSecurityScopedResource()
        defer { if access { folder.stopAccessingSecurityScopedResource() } }
        let target = folder.appendingPathComponent(name)
        var coordinationError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: target, options: .forReplacing, error: &coordinationError) { url in
            do { try data.write(to: url, options: .atomic) } catch { writeError = error }
        }
        if let error = coordinationError ?? writeError { throw error }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for stale in staleFiles(names) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(stale))
        }
    }
}
