import Foundation
import LififyCore
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Runs the launch migrations on a copy of a real store and checks that nothing is lost.
    ///
    /// Skipped in normal test runs. Start it with `TEST_RUNNER_LIFIFY_REHEARSE_STORE=<file>`
    /// pointing at a checkpointed copy of a store (never the original: the copy is migrated).
    /// It writes a report next to the copy (`<file>.report.txt`): one line per moved link kind and
    /// per kind the clean-up changes.
    /// The store's data stays on the Mac; nothing of it is written into the repository.
    @Suite("Store rehearsal", .enabled(if: ProcessInfo.processInfo.environment["LIFIFY_REHEARSE_STORE"] != nil))
    @MainActor
    struct StoreRehearsal {
        @Test func launchMigrationsKeepEveryRecord() async throws {
            let source = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["LIFIFY_REHEARSE_STORE"]))
            var report: [String] = []
            try await withTestStore { _ in
                try FileManager.default.createDirectory(at: AppFiles.supportDirectory, withIntermediateDirectories: true)
                let url = AppFiles.supportDirectory.appendingPathComponent("default.store")
                try FileManager.default.copyItem(at: source, to: url)
                let container = try StoreRecoveryService.makeContainer(url: url)
                LififyDatabase.container = container
                let before = try legacyTexts(container.mainContext)
                LegacyDataMigration.run()
                for kind in RecordLinkMigration.movedKinds {
                    let original = before[kind] ?? [:]
                    let moved = LinkTable.map(kind)
                    let same = original.allSatisfy { key, text in moved[key].map { sameRecord(text, $0) } ?? false }
                    report.append("move \(kind.rawValue): \(original.count) rows, \(moved.count) records, same content: \(same)")
                    #expect(same, "\(kind.rawValue) changed")
                }
                let all = Dictionary(uniqueKeysWithValues: LinkKind.allCases.map { ($0, LinkTable.map($0).count) })
                let removed = LinkCleanup.run(context: container.mainContext)
                for kind in LinkKind.allCases where LinkTable.map(kind).count != all[kind] {
                    report.append("cleanup \(kind.rawValue): \(all[kind] ?? 0) -> \(LinkTable.map(kind).count)")
                }
                report.append("cleanup removed \(removed)")
            }
            try report.joined(separator: "\n").write(to: source.appendingPathExtension("report.txt"), atomically: true, encoding: .utf8)
        }

        /// The link texts of the moved kinds as they are stored before the move.
        private func legacyTexts(_ context: ModelContext) throws -> [LinkKind: [String: String]] {
            var result: [LinkKind: [String: String]] = [:]
            for row in try context.fetch(FetchDescriptor<StoredLink>()) {
                guard let kind = LinkKind(rawValue: row.kindRaw), RecordLinkMigration.movedKinds.contains(kind) else { continue }
                result[kind, default: [:]][row.key] = row.value
            }
            return result
        }

        /// Whether two link texts hold the same record: equal JSON, equal numbers, or equal text.
        private func sameRecord(_ old: String, _ new: String) -> Bool {
            if let a = try? JSONSerialization.jsonObject(with: Data(old.utf8), options: .fragmentsAllowed) as? NSObject,
               let b = try? JSONSerialization.jsonObject(with: Data(new.utf8), options: .fragmentsAllowed) as? NSObject {
                return a.isEqual(b)
            }
            if let a = Double(old), let b = Double(new) { return a == b }
            return old == new
        }
    }
}
