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
    }
}
