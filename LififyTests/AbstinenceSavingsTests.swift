import Foundation
@testable import Lifify
import LififyChallenges
import LififyCore
import LififyFinance
import SwiftData
import Testing

extension LififyRuleTests {
    /// An abstinence can show the money it saved, and the wallet names what each booking was for.
    @Suite("Abstinence savings and wallet kinds")
    @MainActor
    struct AbstinenceSavingsTests {
        @Test func savingsCountTheUnitsNotUsed() {
            let pack = AbstinenceSavings(priceCents: 800, unitName: "Schachtel", lastsHours: 48)
            #expect(pack.saved(over: 10 * 86_400) == 4_000)
            #expect(pack.saved(over: 36 * 3_600) == 600)
            #expect(pack.perMonth == 12_000)
            #expect(AbstinenceSavings(priceCents: 0, lastsHours: 24).saved(over: 86_400) == 0)
        }

        @Test func theTotalAddsEarlierRunsUpToTheirRelapse() async throws {
            try await withTestStore { store in
                let challenge = ChallengeItem(title: "Zigaretten", category: .abstinence, startDate: date(2026, 3, 1, 12), rewardCoins: 9)
                store.context.insert(challenge)
                #expect(AbstinenceSavingsStore.summary(for: challenge, now: date(2026, 3, 3, 12)) == nil)
                AbstinenceSavingsStore.set(AbstinenceSavings(priceCents: 800, unitName: "Schachtel", lastsHours: 48), for: challenge.id)
                AbstinenceSettings.recordRelapse(AbstinenceRelapse(id: UUID(), date: date(2026, 3, 1, 11), lasted: 4 * 86_400), for: challenge.id)
                let summary = try #require(AbstinenceSavingsStore.summary(for: challenge, now: date(2026, 3, 3, 12)))
                #expect(summary.currentRun == 800)
                #expect(summary.total == 2_400)
            }
        }

        @Test func theSettingGoesThroughTheBackupAndLeavesWithItsChallenge() async throws {
            try await withTestStore { _ in
                let id = UUID()
                let setting = AbstinenceSavings(priceCents: 650, unitName: "Dose", lastsHours: 24)
                AbstinenceSavingsStore.set(setting, for: id)
                let records = LinkTable.exportRecords().filter { $0.strings.first == LinkKind.abstinenceSavings.rawValue }
                #expect(records.count == 1)
                AbstinenceSavingsStore.set(nil, for: id)
                records.forEach(LinkTable.restore)
                #expect(AbstinenceSavingsStore.savings(for: id) == setting)
                AbstinenceSettings.remove(for: id)
                #expect(AbstinenceSavingsStore.savings(for: id) == nil)
            }
        }

        @Test func anExceptionCostsTheReachedAverageTimesAFallingFactorAtLeastTheFirstThree() async throws {
            try await withTestStore { store in
                let quit = ChallengeItem(title: "Bier", category: .abstinence, startDate: date(2026, 3, 1, 12), rewardCoins: 9)
                store.context.insert(quit)
                AbstinenceSettings.setDifficulty(.medium, for: quit.id)
                let all = AbstinenceMilestone.allCases
                let reach = { (count: Int) in AbstinenceSettings.setAwarded(Set(all.prefix(count).map(\.rawValue)), for: quit.id) }
                // Medium pays 6, 9, 18, ... per step; no step costs the first three, 33.
                #expect(AbstinenceExceptionOffer.price(for: quit) == 33)
                AbstinenceExceptionOffer.set(true, for: quit, context: store.context)
                let reward = try #require(store.context.fetch(FetchDescriptor<RewardItem>()).first)
                #expect(reward.price == 33)
                #expect(AbstinenceSettings.rewardLink(for: reward.id) == quit.id)
                // One step: 6 × 5 = 30 stays at the floor of 33.
                reach(1)
                #expect(AbstinenceExceptionOffer.price(for: quit) == 33)
                // Five steps: average 21 × (5 − 4 × 4 / 9) = 67.67, rounded to 68; refresh takes it over.
                reach(5)
                AbstinenceExceptionOffer.refresh(quit, context: store.context)
                #expect(reward.price == 68)
                // All steps: exactly the average, 2,175 / 10 = 217.5, rounded to 218.
                reach(all.count)
                let average = Double(all.reduce(0) { $0 + MilestoneBonus.abstinenceCoins($1, .medium) }) / Double(all.count)
                #expect(AbstinenceExceptionOffer.price(for: quit) == Int(average.rounded()))
                #expect(AbstinenceExceptionOffer.price(for: quit) == 218)
                AbstinenceExceptionOffer.set(false, for: quit, context: store.context)
                try #expect(store.context.fetch(FetchDescriptor<RewardItem>()).isEmpty)
            }
        }

        @Test func theExceptionFactorFallsFromFiveToOne() {
            #expect(AbstinenceExceptionOffer.weightedAverage(of: [], stepCount: 10) == 0)
            #expect(AbstinenceExceptionOffer.weightedAverage(of: [10], stepCount: 10) == 50)
            #expect(AbstinenceExceptionOffer.weightedAverage(of: Array(repeating: 10, count: 10), stepCount: 10) == 10)
            // Seven steps: 321 / 7 × (5 − 4 × 6 / 9) = 107 exactly.
            #expect(AbstinenceExceptionOffer.weightedAverage(of: [6, 9, 18, 27, 45, 72, 144], stepCount: 10) == 107)
        }

        @Test func everyWalletBookingNamesItsKind() async throws {
            try await withTestStore { _ in
                let quit = ChallengeItem(title: "Zigaretten", category: .abstinence)
                let gym = ChallengeItem(title: "GYM", category: .sport)
                let day = ChallengeCompletion(challengeID: quit.id, date: .now, earnedCoins: 3)
                let check = ChallengeCompletion(challengeID: gym.id, date: .now, earnedCoins: 50)
                let purchase = UUID()
                let classifier = CoinBookingClassifier(challenges: [quit, gym], completions: [day, check], purchaseIDs: [purchase])
                let line = { (title: String, amount: Int, reference: UUID?) in
                    classifier.line(for: CoinTransaction(title: title, amount: amount, referenceID: reference))
                }
                #expect(line("Level 17 erreicht", 34, nil) == CoinBookingLine(kind: .levelUp, message: "Level 17"))
                #expect(line("Meilenstein: Depotwert · 20.000 €", 8, nil).kind == .milestone)
                #expect(line("Bonus: Zigaretten · 24 Stunden", 45, quit.id).kind == .abstinence)
                #expect(line("Zigaretten", 3, day.id).kind == .abstinence)
                #expect(line("Rückfall: Zigaretten", -40, quit.id).message == "Zigaretten (Rückfall)")
                #expect(line("GYM", 50, check.id) == CoinBookingLine(kind: .challenge, message: "GYM"))
                #expect(line("Kino", -100, purchase).kind == .shop)
                #expect(line("Streak-Freeze: GYM", -30, gym.id).kind == .shop)
            }
        }
    }
}

extension LififyRuleTests {
    /// The "Random" style choice.
    @MainActor
    @Suite struct RandomStyleTests {
        @Test func randomShowsOneRealPaletteForTheWholeRun() {
            let first = AppPalette.resolved(AppPalette.randomRaw)
            #expect(AppPalette.allCases.contains(first))
            #expect(AppPalette.resolved(AppPalette.randomRaw) == first)
            #expect(AppPalette.resolved("brass") == .brass)
            #expect(AppPalette.resolved("unknown") == .green)
        }

        @Test func theCostRatioIsReadFromYahoosFundProfile() {
            let reported = Data(#"{"quoteSummary":{"result":[{"fundProfile":{"feesExpensesInvestment":{"annualReportExpenseRatio":{"raw":0.0022,"fmt":"0.22%"},"netExpRatio":{}}},"defaultKeyStatistics":{}}]}}"#.utf8)
            #expect(FundCostFetcher.parseRatio(reported) == 0.22)
            let fallback = Data(#"{"quoteSummary":{"result":[{"fundProfile":{"feesExpensesInvestment":{"annualReportExpenseRatio":{}}},"defaultKeyStatistics":{"annualReportExpenseRatio":{"raw":0.0012}}}]}}"#.utf8)
            #expect(FundCostFetcher.parseRatio(fallback) == 0.12)
            let none = Data(#"{"quoteSummary":{"result":[{"fundProfile":{"feesExpensesInvestment":{"annualReportExpenseRatio":{}}}}]}}"#.utf8)
            #expect(FundCostFetcher.parseRatio(none) == nil)
        }

        @Test func positionsAreSortedIntoTheirKinds() async throws {
            try await withTestStore { store in
                let etf = PortfolioHolding(name: "MSCI World USD (Acc)", symbol: "IE00BJ0KDQ92", quantity: 1, purchasePriceCents: 100, currentPriceCents: 100)
                let ko = PortfolioHolding(name: "Long 25.408,5729 Pt.", symbol: "DE000FB11UJ8", quantity: 1, purchasePriceCents: 100, currentPriceCents: 100)
                let btc = PortfolioHolding(name: "Bitcoin", symbol: "XF000BTC0017", quantity: 1, purchasePriceCents: 100, currentPriceCents: 100)
                let stock = PortfolioHolding(name: "Apple", symbol: "US0378331005", quantity: 1, purchasePriceCents: 100, currentPriceCents: 100)
                #expect(SecurityKind.of(etf) == .fund)
                #expect(SecurityKind.of(ko) == .derivative)
                #expect(SecurityKind.of(btc) == .crypto)
                #expect(SecurityKind.of(stock) == .stock)
                _ = store
            }
        }
    }
}
