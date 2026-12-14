import Foundation
import LififyChallenges
import LififyCore
import LififyFinance
import LififyHealth
import SwiftData
import Testing
@testable import Lifify

/// Finds the test bundle that carries the release fixtures.
private final class ReleaseFixtureBundleMarker {}

extension LififyRuleTests {
    /// The store and the backup written by 0.6.0 must give back all their data in this version.
    @Suite("Release 0.6.0 fixtures")
    @MainActor
    struct ReleaseFixtureTests {
        /// The URL of a fixture file in the test bundle.
        private func fixture(_ name: String, _ ext: String) throws -> URL {
            try #require(Bundle(for: ReleaseFixtureBundleMarker.self).url(forResource: name, withExtension: ext))
        }

        /// Copies the 0.6.0 store to where the app keeps its store.
        private func installStore() throws -> URL {
            try FileManager.default.createDirectory(at: AppFiles.supportDirectory, withIntermediateDirectories: true)
            let target = AppFiles.supportDirectory.appendingPathComponent("default.store")
            try FileManager.default.copyItem(at: fixture("store-0.6.0", "store"), to: target)
            return target
        }

        @Test func storeFromVersion060KeepsAllData() async throws {
            try await withTestStore { _ in
                let container = try StoreRecoveryService.makeContainer(url: installStore())
                LififyDatabase.container = container
                LegacyDataMigration.run()
                try expectFixtureData(in: container.mainContext)
                try expectRecordsMovedOutOfLinks(container.mainContext)
            }
        }

        @Test func migratedStoreFromVersion060OpensAgain() async throws {
            try await withTestStore { _ in
                let url = try installStore()
                do {
                    let first = try StoreRecoveryService.makeContainer(url: url)
                    try first.mainContext.save()
                }
                do {
                    let migrated = try StoreRecoveryService.makeContainer(url: url)
                    LififyDatabase.container = migrated
                    LegacyDataMigration.run()
                    LififyDatabase.container = nil
                }
                let reopened = try StoreRecoveryService.makeContainer(url: url)
                LififyDatabase.container = reopened
                LegacyDataMigration.run()
                try expectFixtureData(in: reopened.mainContext)
            }
        }

        @Test func backupFromVersion060RestoresAllData() async throws {
            try await withTestStore { store in
                let data = try Data(contentsOf: fixture("backup-0.6.0", "json"))
                try BackupService.restore(data: data, into: store.context)
                try store.context.save()
                try expectFixtureData(in: store.context)
                try expectRecordsMovedOutOfLinks(store.context)
            }
        }

        @Test func everyRecordOfVersion060SurvivesABackupRoundTrip() async throws {
            try await withTestStore { store in
                try BackupService.restore(data: Data(contentsOf: fixture("backup-0.6.0", "json")), into: store.context)
                try store.context.save()
                let exported = try BackupService.exportAll(context: store.context, scope: .all, workoutSnapshot: nil)
                try BackupService.resetApp(from: store.context)
                // Reset leaves some challenge links (as in 0.6.0); empty every kind so the restore alone counts.
                LinkKind.allCases.forEach(LinkTable.clear)
                try store.context.save()
                clearCaches()
                #expect(MilestoneStore.all().isEmpty)
                #expect(Rebalancing.targets().isEmpty)
                try BackupService.restore(data: exported, into: store.context)
                try store.context.save()
                try expectFixtureData(in: store.context)
            }
        }

        /// Checks that the moved kinds live in their models and no link row of them is left.
        private func expectRecordsMovedOutOfLinks(_ context: ModelContext) throws {
            let links = try context.fetch(FetchDescriptor<StoredLink>())
            let moved = Set(RecordLinkMigration.movedKinds.map(\.rawValue))
            #expect(links.filter { moved.contains($0.kindRaw) }.isEmpty)
            try #expect(context.fetchCount(FetchDescriptor<StoredMilestoneLadder>()) >= 1)
            try #expect(context.fetch(FetchDescriptor<StoredKnockOutTerms>()).map(\.isin) == [ReleaseFixture.knockOutISIN])
            try #expect(context.fetch(FetchDescriptor<StoredAbstinenceRelapse>()).map(\.relapseID) == [ReleaseFixture.id(50)])
            try #expect(context.fetch(FetchDescriptor<StoredMealFavorite>()).map(\.title) == ["Porridge"])
        }

        /// Checks every value the fixture writer stored, through the app's own readers.
        private func expectFixtureData(in context: ModelContext) throws {
            clearCaches()
            let id = ReleaseFixture.id
            try #expect(context.fetch(FetchDescriptor<Account>()).map(\.id) == [id(1)])
            try #expect(Set(context.fetch(FetchDescriptor<LedgerEntry>()).map(\.amountCents)) == [-1_299, 1_299])
            try #expect(Set(context.fetch(FetchDescriptor<ChallengeItem>()).map(\.id)) == [id(20), id(21)])
            try #expect(context.fetch(FetchDescriptor<ChallengeCompletion>()).map(\.id) == [id(30)])
            #expect(LinkTable.map(.refund)[id(3).uuidString] == id(2).uuidString)
            #expect(ChallengeDifficultyStore.difficulty(for: id(20)) == .hard)
            #expect(AbstinenceSettings.difficulty(for: id(21)) == .hard)
            expectRecordKinds()
        }

        /// Checks the kinds whose value is a record of its own.
        private func expectRecordKinds() {
            let id = ReleaseFixture.id
            let ladder = MilestoneStore.all().first { $0.id == id(40) }
            #expect(ladder?.title == "Bücher")
            #expect(ladder?.thresholds == [5, 10, 20])
            #expect(ladder?.ownValue == 7)
            if let ladder { #expect(MilestoneStore.reached(ladder, now: ReleaseFixture.day).keys.sorted() == [5]) }
            #expect(StepBadgeStore.earned()["month-50000"] == Date(timeIntervalSince1970: ReleaseFixture.day.timeIntervalSince1970))
            #expect(Rebalancing.targets() == [ReleaseFixture.fundISIN: 6_000])
            #expect(DerivativeTermsStore.terms(for: ReleaseFixture.knockOutISIN) == ReleaseFixture.terms)
            #expect(MealFavorites.all().map(\.title) == ["Porridge"])
            #expect(AbstinenceSettings.relapses(for: id(21)).map(\.id) == [id(50)])
            #expect(AbstinenceSettings.exceptions(for: id(21)).map(\.rewardTitle) == ["Feier"])
            #expect(AbstinenceSettings.notices().map(\.id) == ["n1"])
            #expect(ChallengeCategoryStore.all().map(\.name) == ["Haushalt"])
        }

        /// Drops in-memory copies, so every reader goes to the store.
        private func clearCaches() {
            LinkTable.clearCache()
            AbstinenceSettings.clearCache()
            ChallengeCategoryStore.clearCache()
        }
    }
}
