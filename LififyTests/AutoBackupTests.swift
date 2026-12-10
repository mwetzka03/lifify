import Foundation
import LififyCore
import LififyHealth
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The weekly backup writes a full file into the chosen folder and keeps the newest four.
    @Suite("Automatic backup")
    @MainActor
    struct AutoBackupTests {
        @Test func aBackupIsDueAWeekAfterTheLastOneAndOnlyWithAFolder() {
            let now = date(2026, 12, 9, 12)
            #expect(!AutoBackup.isDue(lastRun: nil, now: now, hasFolder: false))
            #expect(AutoBackup.isDue(lastRun: nil, now: now, hasFolder: true))
            #expect(!AutoBackup.isDue(lastRun: now.addingTimeInterval(-6 * 86_400), now: now, hasFolder: true))
            #expect(AutoBackup.isDue(lastRun: now.addingTimeInterval(-7 * 86_400), now: now, hasFolder: true))
        }

        @Test func onlyOlderAutomaticFilesAreRemoved() {
            let names = [
                "Lifify-Auto-2026-11-04.json", "Lifify-Auto-2026-11-11.json", "Lifify-Auto-2026-11-18.json",
                "Lifify-Auto-2026-11-25.json", "Lifify-Auto-2026-12-02.json", "Lifify-2026-10-01.json", "Notizen.txt"
            ]
            #expect(AutoBackup.staleFiles(names) == ["Lifify-Auto-2026-11-04.json"])
            #expect(AutoBackup.filename(for: date(2026, 12, 9)) == "Lifify-Auto-2026-12-09.json")
        }

        @Test func aRunWritesAReadableFullBackupIntoTheFolder() async throws {
            try await withTestStore { store in
                store.context.insert(Account(name: "Giro", isMain: true))
                try store.context.save()
                let folder = AppFiles.supportDirectory.appendingPathComponent("auto-backup-test", isDirectory: true)
                try? FileManager.default.removeItem(at: folder)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                defer { try? FileManager.default.removeItem(at: folder) }
                try AutoBackup.choose(folder: folder)
                let now = date(2026, 12, 9, 12)
                #expect(AutoBackup.run(context: store.context, workoutSnapshot: { Data("{\"plans\":[],\"sessions\":[],\"meals\":[]}".utf8) }, now: now))
                let file = folder.appendingPathComponent(AutoBackup.filename(for: now))
                let text = try String(contentsOf: file, encoding: .utf8)
                #expect(text.contains("Giro"))
                #expect(AutoBackup.lastRun == now)
                #expect(!AutoBackup.isDue(lastRun: AutoBackup.lastRun, now: now.addingTimeInterval(86_400), hasFolder: AutoBackup.isEnabled))
                AutoBackup.turnOff()
                #expect(!AutoBackup.isEnabled)
            }
        }
    }
}
