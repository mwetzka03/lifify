import Foundation
import LififyChallenges
import LififyCore
import SwiftData
import Testing

extension LififyRuleTests {
    /// Home notices closed with their x.
    @Suite("Notice dismissals")
    @MainActor
    struct NoticeDismissalTests {
        @Test func aClosedDailyNoticeIsBackTheNextDay() async throws {
            try await withTestStore { _ in
                let today = date(2026, 12, 14, 9)
                let tomorrow = date(2026, 12, 15, 9)
                NoticeDismissals.dismiss(NoticeDismissals.dailyKey("freeze", on: today), now: today)
                #expect(NoticeDismissals.isDismissed(NoticeDismissals.dailyKey("freeze", on: date(2026, 12, 14, 22))))
                #expect(!NoticeDismissals.isDismissed(NoticeDismissals.dailyKey("freeze", on: tomorrow)))
            }
        }

        @Test func aOneTimeNoticeStaysClosedAndOldOnesAreForgotten() async throws {
            try await withTestStore { _ in
                NoticeDismissals.dismiss("abstinence:a,b", now: date(2026, 10, 1))
                #expect(NoticeDismissals.isDismissed("abstinence:a,b"))
                NoticeDismissals.dismiss("abstinence:c", now: date(2026, 12, 14))
                // Closed more than 60 days ago, so it is dropped.
                #expect(!NoticeDismissals.isDismissed("abstinence:a,b"))
                #expect(NoticeDismissals.isDismissed("abstinence:c"))
            }
        }
    }
}

extension LififyRuleTests {
    /// The limit on abstinence exceptions.
    @Suite("Abstinence exception limit")
    @MainActor
    struct AbstinenceExceptionLimitTests {
        @Test func aWeeklyLimitStartsAgainOnMonday() {
            let limit = AbstinenceExceptionLimit(count: 2, span: .week)
            let taken = [date(2026, 12, 9, 20), date(2026, 12, 12, 21)]
            #expect(limit.remaining(after: taken, on: date(2026, 12, 13, 12)) == 0)
            #expect(limit.remaining(after: taken, on: date(2026, 12, 14, 8)) == 2)
        }

        @Test func aMonthlyLimitDoesNotResetAfterAWeek() {
            let limit = AbstinenceExceptionLimit(count: 10, span: .month)
            let taken = [date(2026, 12, 2), date(2026, 12, 3), date(2026, 12, 9)]
            #expect(limit.remaining(after: taken, on: date(2026, 12, 21)) == 7)
            #expect(limit.remaining(after: taken, on: date(2027, 1, 1, 9)) == 10)
        }

        @Test func aUsedUpExceptionCannotBeBought() async throws {
            try await withTestStore { store in
                let quit = ChallengeItem(title: "Bier", category: .abstinence, startDate: date(2026, 3, 1, 12), rewardCoins: 9)
                store.context.insert(quit)
                AbstinenceExceptionOffer.set(true, for: quit, context: store.context)
                AbstinenceExceptionLimit.set(AbstinenceExceptionLimit(count: 1, span: .week), for: quit.id)
                let reward = try #require(store.context.fetch(FetchDescriptor<RewardItem>()).first)
                store.context.insert(CoinTransaction(title: "Start", amount: 10_000))
                let first = ChallengeService.purchase(reward: reward, transactions: try store.context.fetch(FetchDescriptor<CoinTransaction>()), context: store.context)
                let second = ChallengeService.purchase(reward: reward, transactions: try store.context.fetch(FetchDescriptor<CoinTransaction>()), context: store.context)
                #expect(first)
                #expect(!second)
                #expect(AbstinenceSettings.exceptions(for: quit.id).count == 1)
            }
        }
    }
}
