import Foundation
import LififyChallenges
import LififyCore
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Past days in the agenda, the date of late coins, and the developer wallet reset.
    @Suite("Agenda and wallet")
    @MainActor
    struct AgendaAndWalletTests {
        @Test func pastDaysOnlyShowDoneChallengesWhileTodayShowsAllDue() async throws {
            try await withTestStore { store in
                let start = date(2026, 3, 2)
                let gym = ChallengeItem(title: "Gym", recurrence: .daily, startDate: start, rewardCoins: 10)
                let read = ChallengeItem(title: "Lesen", recurrence: .daily, startDate: start, rewardCoins: 10)
                store.context.insert(gym)
                store.context.insert(read)
                let past = date(2026, 3, 3)
                store.context.insert(ChallengeCompletion(challengeID: read.id, date: past, earnedCoins: 10))
                let completions: [ChallengeCompletion] = try store.all()
                let now = date(2026, 3, 5)
                #expect(ChallengeService.agenda([gym, read], on: past, completions: completions, now: now).map(\.title) == ["Lesen"])
                #expect(ChallengeService.agenda([gym, read], on: now, completions: completions, now: now).count == 2)
            }
        }

        @Test func aCheckOffOnAnUnplannedDayStillShowsOnThatDay() async throws {
            try await withTestStore { store in
                let monday = date(2026, 11, 30)
                let gym = ChallengeItem(title: "Gym", recurrence: .weekly, startDate: monday, rewardCoins: 10)
                gym.weekdaySet = [2]
                store.context.insert(gym)
                let saturday = date(2026, 12, 5)
                #expect(!ChallengeService.isDue(gym, on: saturday))
                store.context.insert(ChallengeCompletion(challengeID: gym.id, date: saturday, earnedCoins: 10))
                let completions: [ChallengeCompletion] = try store.all()
                #expect(ChallengeService.agenda([gym], on: saturday, completions: completions, now: date(2026, 12, 9)).count == 1)
            }
        }

        @Test func abstinenceNeverShowsInADayList() async throws {
            try await withTestStore { store in
                let day = date(2026, 12, 9)
                let quit = ChallengeItem(title: "Rauchfrei", category: .abstinence, recurrence: .daily, startDate: date(2026, 12, 1))
                let read = ChallengeItem(title: "Lesen", recurrence: .daily, startDate: date(2026, 12, 1))
                store.context.insert(ChallengeCompletion(challengeID: quit.id, date: date(2026, 12, 8), earnedCoins: 3))
                let completions: [ChallengeCompletion] = try store.all()
                #expect(ChallengeService.agenda([quit, read], on: day, completions: completions, now: day).map(\.title) == ["Lesen"])
                // A paid abstinence day in the past stays out as well.
                #expect(ChallengeService.agenda([quit, read], on: date(2026, 12, 8), completions: completions, now: day).isEmpty)
            }
        }

        @Test func aLateCheckOffBooksItsCoinsOnItsOwnDay() async throws {
            try await withTestStore { store in
                let day = date(2026, 3, 2)
                let challenge = ChallengeItem(title: "Gym", category: .todo, startDate: day, rewardCoins: 10)
                store.context.insert(challenge)
                ChallengeService.markCompletedIfNeeded(challenge: challenge, date: day, completions: [], context: store.context)
                let bookings: [CoinTransaction] = try store.all()
                #expect(bookings.count == 1)
                #expect(Calendar.current.isDate(bookings[0].date, inSameDayAs: day))
            }
        }

        @Test func clearingTheWalletRemovesBookingsButKeepsCheckOffs() async throws {
            try await withTestStore { store in
                let day = date(2026, 3, 2)
                let challenge = ChallengeItem(title: "Lesen", category: .todo, startDate: day, rewardCoins: 10)
                store.context.insert(challenge)
                ChallengeService.markCompletedIfNeeded(challenge: challenge, date: day, completions: [], context: store.context)
                store.context.insert(CoinTransaction(title: "Kino", amount: -30))
                #expect(WalletReset.clear(context: store.context) == 2)
                try #expect(store.wallet() == 0)
                try #expect(store.all(ChallengeCompletion.self).count == 1)
            }
        }

        @Test func recurrenceTextsNameTheDaysAndDailyChallengesBecomeQuests() async throws {
            try await withTestStore { _ in
                let weekly = RecurrenceText.describe(recurrence: .weekly, interval: 1, weekdays: [6, 2, 4], start: nil)
                #expect(weekly?.hasSuffix(RecurrenceText.weekdayList([2, 4, 6])) == true)
                #expect(RecurrenceText.weekdayList([1, 2]).components(separatedBy: ", ").count == 2)
                #expect(RecurrenceText.describe(recurrence: .none, interval: 1, weekdays: [], start: nil) == nil)
                #expect(RecurrenceText.describe(recurrence: .daily, interval: 3, weekdays: [], start: nil)?.contains("3") == true)
                let daily = ChallengeItem(title: "Wasser", recurrence: .daily)
                let weeklyItem = ChallengeItem(title: "Gym", recurrence: .weekly)
                let split = RecurrenceText.splitDailyQuests([daily, weeklyItem])
                #expect(split.daily.map(\.title) == ["Wasser"])
                #expect(split.others.map(\.title) == ["Gym"])
            }
        }

        @Test func aPastCheckOffShowsTheXPItPaidWithTheFallForRepeats() async throws {
            try await withTestStore { store in
                let start = date(2026, 3, 2)
                let challenge = ChallengeItem(title: "Lesen", recurrence: .daily, startDate: start, rewardCoins: 25)
                store.context.insert(challenge)
                let first = ChallengeCompletion(challengeID: challenge.id, date: start, earnedCoins: 25)
                let second = ChallengeCompletion(challengeID: challenge.id, date: date(2026, 3, 3), earnedCoins: 25)
                store.context.insert(first)
                store.context.insert(second)
                let completions: [ChallengeCompletion] = try store.all()
                #expect(ExperienceRules.paidXP(of: challenge, on: start, completions: completions) == ExperienceRules.xp(of: challenge, index: 0))
                #expect(ExperienceRules.paidXP(of: challenge, on: date(2026, 3, 3), completions: completions) == ExperienceRules.xp(of: challenge, index: 1))
                #expect(ExperienceRules.paidXP(of: challenge, on: date(2026, 3, 9), completions: completions) == 0)
            }
        }
    }
}
