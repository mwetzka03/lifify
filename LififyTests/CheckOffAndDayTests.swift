import Foundation
import LififyChallenges
import LififyCore
import SwiftData
import Testing

extension LififyRuleTests {
    /// The question before a check-off, and one-time challenges without a day.
    @Suite("Check-off question and one-time day")
    @MainActor
    struct CheckOffAndDayTests {
        @Test func theQuestionNamesCoinsXPAndTheStreakStep() async throws {
            try await withTestStore { store in
                // The streak counts up to today, so the days are relative to it; fixed dates break once they lie in the past.
                let calendar = Calendar.current
                let today = calendar.startOfDay(for: AppClock.now)
                let start = calendar.date(byAdding: .day, value: -14, to: today)!
                let challenge = ChallengeItem(title: "Lesen", recurrence: .daily, startDate: start, rewardCoins: 10)
                store.context.insert(challenge)
                StreakSettings.setEnabled(true, for: challenge.id)
                let yesterday = ChallengeCompletion(
                    challengeID: challenge.id, date: calendar.date(byAdding: .day, value: -1, to: today)!, earnedCoins: 10
                )
                let preview = ChallengeFinish.preview(
                    challenge: challenge, on: today, completions: [yesterday], transactions: [], events: []
                )
                #expect(!preview.isUndo)
                #expect(preview.coins > 0)
                #expect(preview.xp > 0)
                #expect(preview.streakAfter == (preview.streakBefore ?? 0) + 1)
            }
        }

        @Test func takingBackShowsTheBookedCoins() async throws {
            try await withTestStore { store in
                let challenge = ChallengeItem(title: "Lesen", recurrence: .daily, startDate: date(2026, 12, 1), rewardCoins: 10)
                store.context.insert(challenge)
                let done = ChallengeCompletion(challengeID: challenge.id, date: date(2026, 12, 14), earnedCoins: 12)
                let coins = CoinTransaction(date: date(2026, 12, 14), title: "Lesen", amount: 12, referenceID: done.id)
                let preview = ChallengeFinish.preview(
                    challenge: challenge, on: date(2026, 12, 14), completions: [done], transactions: [coins], events: []
                )
                #expect(preview.isUndo)
                #expect(preview.coins == 12)
                #expect(preview.streakAfter == nil)
            }
        }

        @Test func anyDayTakesACheckOffButNeverASecondOneOnTheSameDay() async throws {
            try await withTestStore { store in
                let daily = ChallengeItem(title: "Lesen", recurrence: .daily, startDate: date(2026, 12, 1), rewardCoins: 10)
                let done = ChallengeCompletion(challengeID: daily.id, date: date(2026, 12, 10), earnedCoins: 10)
                store.context.insert(daily)
                // A day without a check-off is free, whether the challenge was due or not.
                #expect(ChallengeFinish.dayChoice(challenge: daily, on: date(2026, 12, 9), completions: [done]) == .free)
                #expect(ChallengeFinish.dayChoice(challenge: daily, on: date(2026, 12, 10, 20), completions: [done]) == .alreadyDone)
            }
        }

        @Test func aOneTimeChallengeDoneOnADayBlocksEveryOtherDay() async throws {
            try await withTestStore { store in
                let once = ChallengeItem(title: "IKEA Alex aufbauen", recurrence: .none, startDate: nil, rewardCoins: 20)
                store.context.insert(once)
                #expect(ChallengeFinish.dayChoice(challenge: once, on: date(2026, 12, 9), completions: []) == .free)
                let done = ChallengeCompletion(challengeID: once.id, date: date(2026, 12, 10), earnedCoins: 20)
                #expect(ChallengeFinish.dayChoice(challenge: once, on: date(2026, 12, 9), completions: [done]) == .oneTimeDoneOn(done.date))
            }
        }

        @Test func aBackdatedCheckOffPaysOnceAndKeepsTheFreezesOfLaterDaysStored() async throws {
            try await withTestStore { store in
                store.defaults.set(true, forKey: AppClock.modeKey)
                defer { AppClock.resetSimulatedDay() }
                let calendar = Calendar.current
                let day = { (offset: Int) in calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: .now))! }
                let challenge = ChallengeItem(title: "Lesen", recurrence: .daily, startDate: day(0), rewardCoins: 10)
                store.context.insert(challenge)
                StreakSettings.setEnabled(true, for: challenge.id)
                var completions = [1, 2, 3, 7].map { ChallengeCompletion(challengeID: challenge.id, date: day($0), earnedCoins: 10) }
                completions.forEach { store.context.insert($0) }
                AppClock.setSimulatedDay(day(8))

                // Day 5 is checked afterward, while days 4 and 6 stay open and use freezes.
                ChallengeService.toggleCompletion(
                    challenge: challenge, date: day(5), completions: completions, transactions: [], context: store.context
                )
                completions = (try? store.context.fetch(FetchDescriptor<ChallengeCompletion>())) ?? []
                let booked = (try? store.context.fetch(FetchDescriptor<CoinTransaction>())) ?? []
                #expect(completions.filter { calendar.isDate($0.date, inSameDayAs: day(5)) }.count == 1)
                #expect(booked.filter { calendar.isDate($0.date, inSameDayAs: day(5)) }.count == 1)

                // The stored freezes are those up to today, not only up to the checked day.
                let derived = ChallengeService.status(for: challenge, endingOn: AppClock.now, completions: completions, events: []).freezeKeys
                #expect(!derived.isEmpty)
                #expect(StreakSettings.state(for: challenge.id)?.usedPeriodKeys.sorted() == derived.sorted())
            }
        }

        @Test func aOneTimeChallengeWithoutADayShowsOnNoDay() async throws {
            try await withTestStore { _ in
                let open = ChallengeItem(title: "IKEA Alex aufbauen", recurrence: .none, startDate: nil)
                let dated = ChallengeItem(title: "Geschenke", recurrence: .none, startDate: date(2026, 12, 19))
                let today = date(2026, 12, 14)
                #expect(ChallengeService.agenda([open, dated], on: today, completions: [], now: today).isEmpty)
                #expect(ChallengeService.agenda([open, dated], on: date(2026, 12, 19), completions: [], now: today).map(\.title) == ["Geschenke"])
            }
        }

        @Test func theCreationStampIsClearedOnceButChosenDaysStay() async throws {
            try await withTestStore { store in
                let made = date(2026, 12, 14, 21, 5)
                let stamped = ChallengeItem(title: "Kabel", recurrence: .none, startDate: date(2026, 12, 14, 21, 4), createdAt: made)
                let chosen = ChallengeItem(title: "Geschenke", recurrence: .none, startDate: date(2026, 12, 20), createdAt: made)
                let daily = ChallengeItem(title: "Lesen", recurrence: .daily, startDate: date(2026, 12, 14, 21, 4), createdAt: made)
                [stamped, chosen, daily].forEach(store.context.insert)
                #expect(OneTimeDay.repairOnce(context: store.context, events: []) == 1)
                #expect(stamped.startDate == nil)
                #expect(chosen.startDate == date(2026, 12, 20))
                #expect(daily.startDate != nil)
                stamped.startDate = date(2026, 12, 15)
                #expect(OneTimeDay.repairOnce(context: store.context, events: []) == 0)
                #expect(stamped.startDate == date(2026, 12, 15))
            }
        }
    }
}
