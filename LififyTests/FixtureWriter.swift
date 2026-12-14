import Foundation
import LififyChallenges
import LififyCore
import LififyFinance
import LififyHealth
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Writes the store and backup fixtures of the current release with fixed identifiers.
    ///
    /// Skipped in normal test runs. Run it once on the release commit with
    /// `TEST_RUNNER_LIFIFY_WRITE_FIXTURES=<folder>`; it writes `store-<version>.store` (with its
    /// `-wal` file, to be checkpointed into one file) and `backup-<version>.json` into that folder.
    /// The data covers every model and every kind of the link table, so a later schema or backup
    /// change can prove that nothing of this release gets lost.
    @Suite("Fixture writer", .enabled(if: ProcessInfo.processInfo.environment["LIFIFY_WRITE_FIXTURES"] != nil))
    @MainActor
    struct FixtureWriter {
        @Test func writeReleaseFixtures() async throws {
            let folder = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["LIFIFY_WRITE_FIXTURES"]))
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let version = AppVersion.current
            try await withTestStore { _ in
                let url = folder.appendingPathComponent("store-\(version).store")
                let container = try StoreRecoveryService.makeContainer(url: url)
                LififyDatabase.container = container
                LinkTable.clearCache()
                let context = container.mainContext
                try ReleaseFixture.fill(context)
                try context.save()
                LififyDatabase.saveSide()
                let backup = try BackupService.exportAll(context: context, scope: .all, workoutSnapshot: nil)
                try backup.write(to: folder.appendingPathComponent("backup-\(version).json"))
            }
        }
    }
}

/// The data of a release fixture, with the fixed identifiers the migration tests check.
@MainActor
enum ReleaseFixture {
    /// The fixed identifier with the given number.
    static func id(_ number: Int) -> UUID {
        UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number))!
    }

    /// The ISIN of the fixture's fund.
    static let fundISIN = "IE00B4L5Y983"
    /// The ISIN of the fixture's knock-out.
    static let knockOutISIN = "DE000AB12345"
    /// The day all fixture dates hang on.
    static let day = date(2026, 12, 5)
    /// The knock-out terms stored in the fixture.
    static let terms = DerivativeTerms(
        direction: .short, strike: 116.4816, ratio: 1, underlyingCurrency: "USD",
        underlyingISIN: "US03703U1079", underlyingName: "Anthropic"
    )

    /// Inserts the records and fills the link table.
    static func fill(_ context: ModelContext) throws {
        insertRecords(context)
        fillRelations()
        fillRecordLinks()
    }

    /// Inserts one record of the main models.
    private static func insertRecords(_ context: ModelContext) {
        let account = Account(id: id(1), name: "Giro", isMain: true)
        context.insert(account)
        context.insert(LedgerEntry(id: id(2), date: day, title: "Netflix", amountCents: -1_299, kind: .expense, accountID: account.id))
        context.insert(LedgerEntry(id: id(3), date: day, title: "Netflix Erstattung", amountCents: 1_299, kind: .income, accountID: account.id))
        context.insert(PortfolioHolding(id: id(5), name: "World", symbol: fundISIN, quantity: 2.5, purchasePriceCents: 10_000, currentPriceCents: 11_000))
        context.insert(ChallengeItem(id: id(20), title: "Lesen", startDate: day))
        context.insert(ChallengeItem(id: id(21), title: "Kein Alkohol", startDate: day))
        context.insert(ChallengeCompletion(id: id(30), challengeID: id(20), date: day, earnedCoins: 10))
        context.insert(CoinTransaction(date: day, title: "Start", amount: 7))
    }

    /// Fills kinds that link records or mark single values. They stay links.
    private static func fillRelations() {
        LinkTable.set(.refund, key: id(3).uuidString, value: id(2).uuidString)
        LinkTable.set(.icon, key: id(2).uuidString, value: "tv")
        LinkTable.set(.challengeDifficulty, key: id(20).uuidString, value: ChallengeDifficulty.hard.rawValue)
        LinkTable.set(.eventOffer, key: id(20).uuidString, value: "false")
        LinkTable.set(.levelRewarded, key: "level", value: "3")
        LinkTable.set(.priceIncreaseNotice, key: id(6).uuidString, value: "1499")
        LinkTable.set(.abstinenceDifficulty, key: id(21).uuidString, value: AbstinenceDifficulty.hard.rawValue)
    }

    /// Fills the kinds whose value is a record of its own.
    private static func fillRecordLinks() {
        var ladder = MilestoneLadder(id: id(40), kind: .custom, thresholds: [5, 10, 20], name: "Bücher", unit: "Bücher", ownValue: 7)
        ladder.stepSize = nil
        MilestoneStore.save(ladder)
        LinkTable.set(.milestoneReached, key: "\(id(40).uuidString)|5", value: String(day.timeIntervalSince1970))
        LinkTable.set(.stepBadges, key: "month-50000", value: String(day.timeIntervalSince1970))
        Rebalancing.setTarget(6_000, for: fundISIN)
        DerivativeTermsStore.replace(with: [TradeRepublicPosition(isin: knockOutISIN, name: "Short 116,4816 $", quantity: 60, derivative: terms)])
        LinkTable.set(.mealFavorites, key: "porridge", value: #"{"id":"porridge","title":"Porridge","nutrients":{"calories":420},"kindRaw":"breakfast"}"#)
        LinkTable.replaceEncoded(.abstinenceRelapses, with: [id(21).uuidString: [AbstinenceRelapse(id: id(50), date: day, lasted: 86_400 * 12)]])
        LinkTable.replaceEncoded(.abstinenceExceptions, with: [id(21).uuidString: [AbstinenceException(id: id(51), date: day, rewardID: id(60), rewardTitle: "Feier")]])
        LinkTable.replaceEncoded(.abstinenceNotices, with: ["all": [AbstinenceNotice(id: "n1", challengeID: id(21), title: "Kein Alkohol", milestone: "week", coins: 20, date: day)]])
        LinkTable.replaceEncoded(.customCategories, with: ["all": [CustomChallengeCategory(id: id(70), name: "Haushalt", separate: true)]])
    }
}
