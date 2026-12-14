import Foundation
import LififyChallenges
import LififyCore
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Holiday and sick pauses of the streaks.
    @Suite("Challenge pauses")
    @MainActor
    struct ChallengePauseTests {
        private let start = date(2026, 3, 2)

        /// The streak of a challenge with check-offs on given day offsets and optional pauses.
        private func status(_ challenge: ChallengeItem, done offsets: [Int], through offset: Int, pauses: [ChallengePause]) -> ChallengeService.StreakStatus {
            ChallengeService.status(
                for: challenge,
                endingOn: days(offset, after: start),
                completions: offsets.map { ChallengeCompletion(challengeID: challenge.id, date: days($0, after: start), earnedCoins: 0) },
                events: [],
                streakState: StreakSettings.State(enabled: true, enabledAt: start, purchased: 0, usedPeriodKeys: []),
                usesStoredState: false,
                pauses: pauses
            )
        }

        /// A pause over the given day offsets.
        private func pause(_ first: Int, _ last: Int) -> ChallengePause {
            ChallengePause(start: days(first, after: start), end: days(last, after: start), reason: .holiday)
        }

        @Test func pausedDaysNeitherBreakTheStreakNorUseAFreeze() {
            let daily = ChallengeItem(title: "Lesen", category: .habit, recurrence: .daily, startDate: start)
            let paused = status(daily, done: [0, 1, 5, 6], through: 6, pauses: [pause(2, 4)])
            #expect(paused.count == 4)
            #expect(paused.freezeKeys.isEmpty)
            let unpaused = status(daily, done: [0, 1, 5, 6], through: 6, pauses: [])
            #expect(unpaused.count < 4 || !unpaused.freezeKeys.isEmpty)
        }

        @Test func theCalorieChallengePausesButStepsAndAbstinenceKeepRunning() {
            let calories = ChallengeItem(title: "Kalorien", category: .habit, recurrence: .daily, startDate: start, externalIdentifier: "nutrition:calories")
            let steps = ChallengeItem(title: "Schritte", category: .habit, recurrence: .daily, startDate: start, externalIdentifier: "health:steps")
            let abstinence = ChallengeItem(title: "Kein Zucker", category: .abstinence, recurrence: .daily, startDate: start)
            #expect(ChallengePauseStore.applies(to: calories))
            #expect(!ChallengePauseStore.applies(to: steps))
            #expect(!ChallengePauseStore.applies(to: abstinence))
            let walked = status(steps, done: [0, 1, 5, 6], through: 6, pauses: [pause(2, 4)])
            let read = status(ChallengeItem(title: "Lesen", category: .habit, recurrence: .daily, startDate: start), done: [0, 1, 5, 6], through: 6, pauses: [])
            #expect(walked == read)
        }

        @Test func aWeekWithOneCheckOffIsFreeOnceThePauseTouchesIt() {
            let weekly = ChallengeItem(title: "Putzen", category: .habit, recurrence: .weekly, startDate: start)
            // Done in weeks one and three; week two holds one paused day.
            let paused = status(weekly, done: [0, 14], through: 14, pauses: [pause(9, 9)])
            #expect(paused.count == 2)
            #expect(paused.freezeKeys.isEmpty)
            #expect(pause(9, 9).overlaps(from: days(7, after: start), to: days(14, after: start)))
            #expect(!pause(9, 9).overlaps(from: days(10, after: start), to: days(14, after: start)))
        }

        @Test func pausesSurviveAChallengeBackup() async throws {
            try await withTestStore { store in
                let saved = pause(3, 8)
                ChallengePauseStore.save(saved)
                let data = try BackupService.exportAll(context: store.context, scope: .challenges, workoutSnapshot: nil)
                ChallengePauseStore.reset()
                #expect(ChallengePauseStore.all().isEmpty)
                try BackupService.restore(data: data, into: store.context)
                #expect(ChallengePauseStore.all() == [saved])
                #expect(ChallengePauseStore.pause(on: days(5, after: start))?.id == saved.id)
            }
        }
    }
}
