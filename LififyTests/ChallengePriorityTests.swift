import Foundation
import LififyChallenges
import LififyCore
import SwiftData
import Testing
@testable import Lifify

/// Finds the test bundle that carries the stored fixtures.
private final class PriorityFixtureBundleMarker {}

extension LififyRuleTests {
    /// The priority of a challenge: its order on the board, its storage, and its backup.
    @Suite("Challenge priority")
    @MainActor
    struct ChallengePriorityTests {
        /// A reduced challenge for the section rules.
        private func item(_ title: String, _ priority: ChallengePriority, category: String = ChallengeCategory.other.rawValue) -> ChallengeSections.Challenge {
            ChallengeSections.Challenge(id: UUID(), categoryRaw: category, title: title, priority: priority)
        }

        /// The titles of a section, in board order.
        private func titles(_ section: ChallengeSections.Section?, _ items: [ChallengeSections.Challenge]) -> [String] {
            let byID = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0.title) })
            return section?.challengeIDs.compactMap { byID[$0] } ?? []
        }

        @Test func highComesFirstThenMediumThenLowEachAlphabetical() {
            let items = [
                item("Zimmer", .low), item("aufräumen", .medium), item("Steuer", .high),
                item("Abwasch", .low), item("Bad", .high), item("Müll", .medium)
            ]
            let sections = ChallengeSections.make(challenges: items, customs: [])
            #expect(titles(sections.first, items) == ["Bad", "Steuer", "aufräumen", "Müll", "Abwasch", "Zimmer"])
        }

        @Test func titlesCompareLikeTheUserSeesThem() {
            let items = [item("Lesen 10", .medium), item("Lesen 2", .medium), item("lesen 1", .medium)]
            #expect(ChallengeSections.ordered(items).map(\.title) == ["lesen 1", "Lesen 2", "Lesen 10"])
        }

        @Test func everySectionIsOrderedOnItsOwn() {
            let custom = UUID()
            let customRaw = ChallengeCategoryStore.raw(custom)
            let items = [
                item("Rauchen", .low, category: ChallengeCategory.abstinence.rawValue),
                item("Alkohol", .high, category: ChallengeCategory.abstinence.rawValue),
                item("Laufen", .medium, category: ChallengeCategory.sport.rawValue),
                item("Yoga", .high, category: ChallengeCategory.sport.rawValue),
                item("Fenster", .low, category: customRaw),
                item("Boden", .medium, category: customRaw),
                item("Anrufen", .low),
                item("Zahnarzt", .high)
            ]
            let sections = ChallengeSections.make(
                challenges: items,
                customs: [ChallengeSections.Custom(id: custom, name: "Haushalt", separate: true)]
            )
            #expect(sections.map(\.id) == ["abstinence", "sport", custom.uuidString, "rest"])
            #expect(titles(sections[0], items) == ["Alkohol", "Rauchen"])
            #expect(titles(sections[1], items) == ["Yoga", "Laufen"])
            #expect(titles(sections[2], items) == ["Boden", "Fenster"])
            #expect(titles(sections[3], items) == ["Zahnarzt", "Anrufen"])
        }

        @Test func pinnedChallengesKeepTheirPinOrderAndLeaveTheSection() async throws {
            try await withTestStore { _ in
                let low = item("Aaa", .low)
                let high = item("Zzz", .high)
                let other = item("Mmm", .medium)
                ChallengePinStore.pin(low.id)
                ChallengePinStore.pin(high.id)
                #expect(ChallengePinStore.ids() == [low.id, high.id])
                let section = try #require(ChallengeSections.make(challenges: [low, high, other], customs: []).first)
                #expect(ChallengePinLayout.below(ids: section.challengeIDs, pinned: ChallengePinStore.ids()) == [other.id])
            }
        }

        @Test func newChallengeAndUnknownValueReadAsMedium() {
            let challenge = ChallengeItem(title: "Lesen")
            #expect(challenge.priority == .medium)
            challenge.priorityRaw = "urgent"
            #expect(challenge.priority == .medium)
            challenge.priority = .high
            #expect(challenge.priorityRaw == "high")
        }

        @Test func storeFromVersion060GivesMedium() async throws {
            try await withTestStore { _ in
                try FileManager.default.createDirectory(at: AppFiles.supportDirectory, withIntermediateDirectories: true)
                let url = AppFiles.supportDirectory.appendingPathComponent("default.store")
                let source = try #require(Bundle(for: PriorityFixtureBundleMarker.self).url(forResource: "store-0.6.0", withExtension: "store"))
                try FileManager.default.copyItem(at: source, to: url)
                let container = try StoreRecoveryService.makeContainer(url: url)
                let challenges = try container.mainContext.fetch(FetchDescriptor<ChallengeItem>())
                #expect(challenges.count == 2)
                #expect(challenges.allSatisfy { $0.priority == .medium })
            }
        }

        @Test func storeFromVersion070GivesMediumAndKeepsItsChallenge() async throws {
            try await withTestStore { _ in
                try FileManager.default.createDirectory(at: AppFiles.supportDirectory, withIntermediateDirectories: true)
                let url = AppFiles.supportDirectory.appendingPathComponent("default.store")
                let schema = Schema(versionedSchema: LififySchemaV9.self)
                do {
                    let old = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
                    old.mainContext.insert(LififySchemaV4.ChallengeItem(title: "Lesen"))
                    try old.mainContext.save()
                }
                let container = try StoreRecoveryService.makeContainer(url: url)
                let challenge = try #require(try container.mainContext.fetch(FetchDescriptor<ChallengeItem>()).first)
                #expect(challenge.title == "Lesen")
                #expect(challenge.priority == .medium)
                challenge.priority = .high
                try container.mainContext.save()
                let reopened = try StoreRecoveryService.makeContainer(url: url)
                #expect(try reopened.mainContext.fetch(FetchDescriptor<ChallengeItem>()).first?.priority == .high)
            }
        }

        @Test(arguments: [BackupScope.all, .challenges])
        func backupRoundTripKeepsThePriority(scope: BackupScope) async throws {
            try await withTestStore { store in
                let expected: [String: ChallengePriority] = ["Steuer": .high, "Lesen": .medium, "Fenster": .low]
                for (title, priority) in expected { store.context.insert(ChallengeItem(title: title, priority: priority)) }
                try store.context.save()
                let exported = try BackupService.exportAll(context: store.context, scope: scope, workoutSnapshot: nil)
                try BackupService.resetApp(from: store.context)
                try store.context.save()
                #expect(try store.all(ChallengeItem.self).isEmpty)
                try BackupService.restore(data: exported, into: store.context)
                try store.context.save()
                let restored = Dictionary(uniqueKeysWithValues: try store.all(ChallengeItem.self).map { ($0.title, $0.priority) })
                #expect(restored == expected)
            }
        }

        @Test func backupFromVersion060GivesMedium() async throws {
            try await withTestStore { store in
                let source = try #require(Bundle(for: PriorityFixtureBundleMarker.self).url(forResource: "backup-0.6.0", withExtension: "json"))
                try BackupService.restore(data: Data(contentsOf: source), into: store.context)
                try store.context.save()
                let challenges = try store.all(ChallengeItem.self)
                #expect(challenges.count == 2)
                #expect(challenges.allSatisfy { $0.priority == .medium })
            }
        }
    }
}
