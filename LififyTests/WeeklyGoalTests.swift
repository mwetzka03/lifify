import Foundation
import LififyChallenges
import LififyCore
import LififyFinance
import SwiftData
import Testing

extension LififyRuleTests {
    /// A weekly challenge keeps a fixed goal per week, even after past events were deleted.
    @Suite("Weekly goal")
    @MainActor
    struct WeeklyGoalTests {
        /// The owner's case: three trainings a week from a linked calendar, and the empty past
        /// events deleted, so only the trainings' own events remain.
        private func gym(_ store: TestStore) -> (ChallengeItem, [ChallengeCalendarEvent], [ChallengeCompletion]) {
            let gym = ChallengeItem(title: "GYM", category: .sport, recurrence: .weekly, startDate: date(2026, 11, 25, 18), rewardCoins: 10)
            gym.weekdaySet = [2, 4, 6]
            store.context.insert(gym)
            let trained = [date(2026, 11, 26, 19), date(2026, 11, 27, 18), date(2026, 12, 5, 18)]
            let future = [date(2026, 12, 14, 18), date(2026, 12, 16, 18), date(2026, 12, 18, 18)]
            let events = (trained + future).map { start in
                let event = ChallengeCalendarEvent(title: "GYM", startDate: start, endDate: start.addingTimeInterval(3600))
                event.linkedChallengeID = gym.id
                return event
            }
            let completions = trained.map { ChallengeCompletion(challengeID: gym.id, date: $0, earnedCoins: 10) }
            return (gym, events, completions)
        }

        private func state(purchased: Int) -> StreakSettings.State {
            StreakSettings.State(enabled: true, enabledAt: date(2026, 11, 24, 22), purchased: purchased, usedPeriodKeys: [])
        }

        @Test func missedWeeksSpendFreezesThenBreakTheStreak() async throws {
            try await withTestStore { store in
                let (gym, events, completions) = gym(store)
                let today = date(2026, 12, 14, 12)
                let status = ChallengeService.status(for: gym, endingOn: today, completions: completions, events: events,
                                                     streakState: state(purchased: 0), usesStoredState: false, pauses: [])
                // 1 of 3 needs both starting freezes; 0 of 3 the week after needs three, none are
                // left, so the streak is 0. That is the owner's GYM case.
                #expect(status.freezeKeys.count == 2)
                #expect(status.count == 0)
                #expect(status.required == 3)
                // With three more freezes bought, the second week is covered as well.
                let covered = ChallengeService.status(for: gym, endingOn: today, completions: completions, events: events,
                                                      streakState: state(purchased: 3), usesStoredState: false, pauses: [])
                #expect(covered.freezeKeys.count == 5)
                #expect(covered.count == 3)
            }
        }

        @Test func aGoalTypedByHandCountsAnyDay() async throws {
            try await withTestStore { store in
                let (gym, events, _) = gym(store)
                WeeklyTarget.setManual(2, for: gym.id)
                let twice = [date(2026, 11, 30, 7), date(2026, 12, 1, 7), date(2026, 12, 7, 7), date(2026, 12, 8, 7)]
                    .map { ChallengeCompletion(challengeID: gym.id, date: $0, earnedCoins: 10) }
                let status = ChallengeService.status(for: gym, endingOn: date(2026, 12, 14, 12), completions: twice, events: events,
                                                     streakState: state(purchased: 0), usesStoredState: false, pauses: [])
                #expect(status.freezeKeys.isEmpty)
                #expect(status.count == 4)
                #expect(status.required == 2)
            }
        }

        @Test func theAutomaticGoalReadsWeekdaysOrTheBusiestWeek() {
            #expect(WeeklyTarget.automatic(weekdays: [2, 4, 6], eventDates: []) == 3)
            let dates = [date(2026, 12, 14), date(2026, 12, 16), date(2026, 12, 22)]
            #expect(WeeklyTarget.automatic(weekdays: [], eventDates: dates) == 2)
            // Linked events win over weekdays, since the direct link sets the goal.
            #expect(WeeklyTarget.automatic(weekdays: [2, 4, 6], eventDates: dates) == 2)
            #expect(WeeklyTarget.automatic(weekdays: [], eventDates: []) == nil)
        }
    }
}

extension LififyRuleTests {
    /// The depot's change on the finance overview.
    @Suite("Depot change today")
    @MainActor
    struct DepotChangeTodayTests {
        @Test func theRunningPeriodShowsTodaysMoveNotZero() async throws {
            try await withTestStore { store in
                let fund = PortfolioHolding(name: "MSCI World", symbol: "IE00BJ0KDQ92", quantity: 10, purchasePriceCents: 9_000, currentPriceCents: 10_000)
                store.context.insert(fund)
                PreviousCloseStore.set(9_900, for: fund.id)
                let now = FinanceClock.now
                let month = ForecastPeriod(start: Calendar.current.startOfDay(for: now.addingTimeInterval(-86_400 * 3)),
                                           end: now.addingTimeInterval(86_400 * 20))
                let change = FinanceOverviewData.portfolioChange(of: [fund], in: month, basis: PortfolioBasis.today.rawValue, unit: PortfolioUnit.eur.rawValue)
                #expect(change.cents == 1_000)
            }
        }
    }
}
