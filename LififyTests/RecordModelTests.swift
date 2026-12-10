import Foundation
import LififyChallenges
import LififyCore
import LififyFinance
import LififyHealth
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Records with their own life are models since schema version 5; the link rows of 0.6.0
    /// move into them once, and links whose record is gone are removed.
    @Suite("Record models")
    @MainActor
    struct RecordModelTests {
        /// Inserts a link row the way 0.6.0 stored it, bypassing the bridge.
        private func insertLegacyLink(_ kind: LinkKind, key: String, value: String, in store: TestStore) throws {
            let context = try #require(LififyDatabase.sideContext)
            context.insert(StoredLink(kind: kind, key: key, value: value))
            try context.save()
            LinkTable.clearCache()
        }

        /// Counts the link rows of a kind that are still in the store.
        private func legacyRows(_ kind: LinkKind) throws -> Int {
            let raw = kind.rawValue
            let context = try #require(LififyDatabase.sideContext)
            return try context.fetchCount(FetchDescriptor<StoredLink>(predicate: #Predicate { $0.kindRaw == raw }))
        }

        @Test func linkRowsMoveIntoTheirModels() async throws {
            try await withTestStore { store in
                try insertLegacyLink(.rebalanceTarget, key: "IE00B4L5Y983", value: "2500", in: store)
                try insertLegacyLink(.stepBadges, key: "month-30000", value: "1764936000.0", in: store)
                RecordLinkMigration.run(try #require(LififyDatabase.sideContext))
                LinkTable.clearCache()
                #expect(Rebalancing.targets() == ["IE00B4L5Y983": 2_500])
                #expect(StepBadgeStore.earned()["month-30000"] == Date(timeIntervalSince1970: 1_764_936_000))
                #expect(try legacyRows(.rebalanceTarget) == 0)
                #expect(try legacyRows(.stepBadges) == 0)
                #expect(try store.all(StoredRebalanceTarget.self).map(\.basisPoints) == [2_500])
            }
        }

        @Test func aRecordThatExistsWinsOverItsOldLinkRow() async throws {
            try await withTestStore { store in
                Rebalancing.setTarget(4_000, for: "IE00B4L5Y983")
                try insertLegacyLink(.rebalanceTarget, key: "IE00B4L5Y983", value: "2500", in: store)
                RecordLinkMigration.run(try #require(LififyDatabase.sideContext))
                LinkTable.clearCache()
                #expect(Rebalancing.targets() == ["IE00B4L5Y983": 4_000])
                #expect(try legacyRows(.rebalanceTarget) == 0)
            }
        }

        @Test func anUnreadableLinkRowStaysAndTheMoveStillFinishes() async throws {
            try await withTestStore { store in
                try insertLegacyLink(.milestoneLadders, key: UUID().uuidString, value: "not json", in: store)
                let context = try #require(LififyDatabase.sideContext)
                RecordLinkMigration.run(context)
                #expect(try legacyRows(.milestoneLadders) == 1)
                #expect(LegacyDataMigration.isFinished(RecordLinkMigration.area, context: context))
            }
        }

        @Test func theMoveRunsOnlyOnce() async throws {
            try await withTestStore { store in
                let context = try #require(LififyDatabase.sideContext)
                RecordLinkMigration.run(context)
                try insertLegacyLink(.rebalanceTarget, key: "IE00B4L5Y983", value: "2500", in: store)
                RecordLinkMigration.run(context)
                #expect(try legacyRows(.rebalanceTarget) == 1)
            }
        }

        @Test func listsKeepTheirOrderAndOwner() async throws {
            try await withTestStore { _ in
                let challenge = UUID()
                let first = AbstinenceRelapse(id: UUID(), date: date(2026, 3, 1), lasted: 3_600)
                let second = AbstinenceRelapse(id: UUID(), date: date(2026, 2, 1), lasted: 7_200)
                AbstinenceSettings.recordRelapse(first, for: challenge)
                AbstinenceSettings.recordRelapse(second, for: challenge)
                let before = AbstinenceSettings.relapses(for: challenge)
                AppDefaults.clearCaches()
                #expect(AbstinenceSettings.relapses(for: challenge) == before)
                #expect(AbstinenceSettings.relapses(for: UUID()).isEmpty)
            }
        }

        @Test func cleanupRemovesLinksOfDeletedRecords() async throws {
            try await withTestStore { store in
                let kept = ChallengeItem(title: "Lesen")
                let gone = ChallengeItem(title: "Laufen")
                store.context.insert(kept)
                store.context.insert(gone)
                try store.context.save()
                ChallengeDifficultyStore.set(.hard, for: kept.id)
                ChallengeDifficultyStore.set(.hard, for: gone.id)
                LinkTable.set(.icon, key: gone.id.uuidString, value: "book")
                store.context.delete(gone)
                try store.context.save()

                #expect(LinkCleanup.run(context: store.context) == 1)
                #expect(LinkTable.map(.challengeDifficulty).keys.sorted() == [kept.id.uuidString])
                // Icons can belong to several models, so they are never cleaned.
                #expect(LinkTable.map(.icon)[gone.id.uuidString] == "book")
            }
        }

        @Test func cleanupRemovesARefundLinkWhenEitherBookingIsGone() async throws {
            try await withTestStore { store in
                let original = LedgerEntry(date: date(2026, 3, 1), title: "Kauf", amountCents: -2_000, kind: .expense)
                let refund = LedgerEntry(date: date(2026, 3, 5), title: "Erstattung", amountCents: 2_000, kind: .income)
                store.context.insert(original)
                store.context.insert(refund)
                try store.context.save()
                RefundLinkStore.link(refundID: refund.id, to: original.id)
                #expect(LinkCleanup.run(context: store.context) == 0)
                store.context.delete(original)
                try store.context.save()
                #expect(LinkCleanup.run(context: store.context) == 1)
                #expect(!RefundLinkStore.isRefund(refund.id))
            }
        }

        @Test func cleanupDropsReachedStepsOfRemovedLadders() async throws {
            try await withTestStore { store in
                let ladder = MilestoneLadder(kind: .custom, thresholds: [1], name: "Bücher")
                MilestoneStore.save(ladder)
                RecordTable.set(StoredMilestoneStep.self, key: "\(ladder.id.uuidString)|1", value: date(2026, 3, 1))
                RecordTable.set(StoredMilestoneStep.self, key: "\(UUID().uuidString)|1", value: date(2026, 3, 1))
                #expect(LinkCleanup.run(context: store.context) == 1)
                #expect(MilestoneStore.reached(ladder, now: date(2026, 3, 2)).keys.sorted() == [1])
            }
        }

        @Test func aSavedDeletionTriggersTheNextCleanup() async throws {
            try await withTestStore { store in
                let challenge = ChallengeItem(title: "Lesen")
                store.context.insert(challenge)
                try store.context.save()
                ChallengeDifficultyStore.set(.hard, for: challenge.id)
                LinkCleanup.observeDeletions(in: store.context)
                LinkCleanup.runIfDeleted(context: store.context)
                #expect(LinkTable.map(.challengeDifficulty).count == 1)
                store.context.delete(challenge)
                try store.context.save()
                LinkCleanup.runIfDeleted(context: store.context)
                #expect(LinkTable.map(.challengeDifficulty).isEmpty)
            }
        }
    }
}
