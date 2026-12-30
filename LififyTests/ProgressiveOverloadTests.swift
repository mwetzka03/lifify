import Foundation
import LififyCore
import LififyHealth
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The next weight follows the last session, and the volume is listed per session.
    @Suite("Progressive overload")
    @MainActor
    struct ProgressiveOverloadTests {
        /// Builds a finished session with one exercise.
        private func session(_ day: Int, sets: [(weight: Double, reps: Int, target: Int, done: Bool)], code: String = "bench") -> WorkoutSession {
            var session = WorkoutSession(plan: WorkoutPlan(name: "Push"), now: date(2026, 3, day))
            session.finishedAt = date(2026, 3, day, 13)
            session.exercises = [WorkoutSessionExercise(code: code, name: "Bank", restSeconds: 90, sets: sets.map {
                WorkoutSessionSet(weightKg: $0.weight, reps: $0.reps, completed: $0.done, targetWeightKg: $0.weight, targetReps: $0.target)
            })]
            return session
        }

        @Test func beatingTheTargetRepsOnceKeepsTheWeight() {
            let last = session(3, sets: [(60, 9, 8, true), (60, 10, 8, true)])
            let next = ProgressiveOverload.suggestion(sessions: [last], exerciseCode: "bench", step: 2.5)
            #expect(next == .init(weightKg: 60, lastWeightKg: 60, reason: .hold))
        }

        @Test func threeSessionsAtTheSameWeightWithEveryTargetRepRaiseTheWeight() {
            let three = (1...3).map { session($0, sets: [(70, 8, 8, true), (70, 8, 8, true), (70, 8, 8, true)]) }
            let next = ProgressiveOverload.suggestion(sessions: three, exerciseCode: "bench", step: 2.5)
            #expect(next == .init(weightKg: 72.5, lastWeightKg: 70, reason: .raised))
            let two = Array(three.suffix(2))
            #expect(ProgressiveOverload.suggestion(sessions: two, exerciseCode: "bench", step: 2.5)?.reason == .hold)
        }

        @Test func aMissedRepAmongThreeSessionsKeepsTheWeight() {
            let sessions = [session(1, sets: [(60, 8, 8, true)]), session(2, sets: [(60, 7, 8, true)]), session(3, sets: [(60, 8, 8, true)])]
            #expect(ProgressiveOverload.suggestion(sessions: sessions, exerciseCode: "bench", step: 2.5)?.reason == .hold)
        }

        @Test func aMissedRepKeepsTheWeight() {
            let older = session(1, sets: [(55, 8, 8, true)])
            let last = session(3, sets: [(60, 8, 8, true), (60, 7, 8, true)])
            let next = ProgressiveOverload.suggestion(sessions: [older, last], exerciseCode: "bench", step: 2.5)
            #expect(next == .init(weightKg: 60, lastWeightKg: 60, reason: .hold))
        }

        @Test func anUnfinishedSetKeepsTheWeight() {
            let last = session(3, sets: [(60, 9, 8, true), (60, 9, 8, false)])
            #expect(ProgressiveOverload.suggestion(sessions: [last], exerciseCode: "bench", step: 2.5)?.raised == false)
        }

        @Test func goingDownRestartsTheCountAtTheNewWeight() {
            let heavy = (1...3).map { session($0, sets: [(70, 8, 8, true), (70, 8, 8, true)]) }
            let ready = ProgressiveOverload.suggestion(sessions: heavy, exerciseCode: "bench", step: 2.5)
            #expect(ready == .init(weightKg: 72.5, lastWeightKg: 70, reason: .raised))
            // One session at 68: hold at 68, no push back to 70 and no increase.
            var down = heavy + [session(4, sets: [(68, 8, 8, true), (68, 8, 8, true)])]
            #expect(ProgressiveOverload.suggestion(sessions: down, exerciseCode: "bench", step: 2.5) == .init(weightKg: 68, lastWeightKg: 68, reason: .hold))
            // Two sessions at 68 still hold; the third raises.
            down.append(session(5, sets: [(68, 8, 8, true), (68, 8, 8, true)]))
            #expect(ProgressiveOverload.suggestion(sessions: down, exerciseCode: "bench", step: 2.5)?.reason == .hold)
            down.append(session(6, sets: [(68, 8, 8, true), (68, 8, 8, true)]))
            #expect(ProgressiveOverload.suggestion(sessions: down, exerciseCode: "bench", step: 2.5) == .init(weightKg: 70.5, lastWeightKg: 68, reason: .raised))
        }

        /// A lighter session among the last three (68 kg between 70 kg sessions) blocks the increase,
        /// even though 70 kg is the usual weight and stays prefilled.
        @Test func aLighterSessionAmongTheLastThreeBlocksTheIncrease() {
            let weights = [70.0, 68, 70]
            let mixed = weights.enumerated().map { index, weight in
                session(index + 1, sets: [(weight, 8, 8, true), (weight, 8, 8, true)])
            }
            #expect(ProgressiveOverload.suggestion(sessions: mixed, exerciseCode: "bench", step: 2.5) == .init(weightKg: 70, lastWeightKg: 70, reason: .hold))
        }

        @Test func lighterSetsDoNotCountAgainstTheTopWeight() {
            let mixed = (1...3).map { session($0, sets: [(50, 8, 8, true), (70, 8, 8, true), (70, 8, 8, true)]) }
            #expect(ProgressiveOverload.suggestion(sessions: mixed, exerciseCode: "bench", step: 2.5)?.reason == .raised)
        }

        @Test func aDeloadStillWinsWhenThreeSessionsStalled() {
            let stalled = [session(1, reps: 7), session(3, reps: 6), session(5, reps: 7)]
            let history = stalled.reversed().map { $0.exercises[0].sets }
            #expect(ProgressiveOverload.next(history: history, step: 2.5)?.reason == .deload)
        }

        /// A session whose sets all carry the same reps in reserve, which no longer matters.
        private func session(_ day: Int, reserve: Int? = nil, reps: Int = 9) -> WorkoutSession {
            var built = session(day, sets: [(60, reps, 8, true), (60, reps, 8, true)])
            for index in built.exercises[0].sets.indices { built.exercises[0].sets[index].repsInReserve = reserve }
            return built
        }

        @Test func repsInReserveNoLongerMatter() {
            let suggest = { (sessions: [WorkoutSession]) in ProgressiveOverload.suggestion(sessions: sessions, exerciseCode: "bench", step: 2.5) }
            let plain = [1, 3, 5].map { session($0, reserve: nil, reps: 8) }
            let none = [1, 3, 5].map { session($0, reserve: 0, reps: 8) }
            let many = [1, 3, 5].map { session($0, reserve: 5, reps: 8) }
            let expected = ProgressiveOverload.Suggestion(weightKg: 62.5, lastWeightKg: 60, reason: .raised)
            #expect(suggest(plain) == expected)
            #expect(suggest(none) == expected)
            #expect(suggest(many) == expected)
            #expect(suggest([session(3, reserve: 5)])?.reason == .hold)
            #expect(suggest([session(3, reserve: 0)])?.reason == .hold)
        }

        @Test func threeStalledSessionsSuggestALighterWeek() {
            let stalled = [session(1, reps: 7), session(3, reps: 6), session(5, reps: 7)]
            let next = ProgressiveOverload.suggestion(sessions: stalled, exerciseCode: "bench", step: 2.5)
            #expect(next == .init(weightKg: 52.5, lastWeightKg: 60, reason: .deload))
            let twoOnly = ProgressiveOverload.suggestion(sessions: Array(stalled.prefix(2)), exerciseCode: "bench", step: 2.5)
            #expect(twoOnly?.reason == .hold)
            let progressed = [session(1, reps: 8)] + stalled.suffix(2)
            #expect(ProgressiveOverload.suggestion(sessions: progressed, exerciseCode: "bench", step: 2.5)?.reason == .hold)
        }

        @Test func olderTrainingFilesReadWithoutRepsInReserve() throws {
            let old = #"{"id":"6E1A3C1E-1D0B-4F4B-9B1E-2D6B7B1C9A10","weightKg":60,"reps":8,"completed":true,"targetWeightKg":60,"targetReps":8}"#
            let set = try JSONDecoder().decode(WorkoutSessionSet.self, from: Data(old.utf8))
            #expect(set.repsInReserve == nil)
            var withReserve = set
            withReserve.repsInReserve = 2
            let again = try JSONDecoder().decode(WorkoutSessionSet.self, from: JSONEncoder().encode(withReserve))
            #expect(again.repsInReserve == 2)
        }

        @Test func muscleVolumeCountsThisWeekAndNamesLongUntrainedMuscles() {
            let muscles: (String) -> [String] = { ["bench": ["pectorals", "triceps"], "row": ["upper back"], "bike": ["cardiovascular system"]][$0] ?? [] }
            let thisWeek = session(12, sets: [(60, 8, 8, true), (60, 8, 8, false)])
            let earlier = session(1, sets: [(40, 10, 10, true)], code: "row")
            let cardio = session(11, sets: [(0, 1, 1, true)], code: "bike")
            let now = date(2026, 3, 12, 18)
            let lines = MuscleVolume.week(of: now, sessions: [thisWeek, earlier, cardio], muscles: muscles)
            #expect(lines.map(\.muscle) == ["pectorals", "triceps"])
            #expect(lines.first?.sets == 1)
            #expect(lines.first?.volumeKg == 480)
            let untrained = MuscleVolume.untrained(sessions: [thisWeek, earlier], muscles: muscles, now: date(2026, 3, 20))
            #expect(untrained.map(\.muscle) == ["upper back"])
            #expect(untrained.first?.days == 19)
        }

        @Test func aSessionWithoutTheExerciseIsSkipped() {
            let bench = session(1, sets: [(50, 9, 8, true)])
            let other = session(3, sets: [(20, 8, 8, true)], code: "row")
            #expect(ProgressiveOverload.suggestion(sessions: [bench, other], exerciseCode: "bench", step: 5)?.weightKg == 50)
            let benchTwo = session(5, sets: [(50, 9, 8, true)])
            let benchThree = session(7, sets: [(50, 9, 8, true)])
            #expect(ProgressiveOverload.suggestion(sessions: [bench, other, benchTwo, benchThree], exerciseCode: "bench", step: 5)?.weightKg == 55)
            #expect(ProgressiveOverload.suggestion(sessions: [other], exerciseCode: "bench", step: 5) == nil)
        }

        @Test func bodyweightGetsNoSuggestion() {
            let last = session(3, sets: [(0, 12, 10, true)])
            #expect(ProgressiveOverload.suggestion(sessions: [last], exerciseCode: "bench", step: 2.5) == nil)
        }

        @Test func volumeCountsCompletedSetsNewestFirst() {
            let older = session(1, sets: [(50, 10, 10, true), (50, 10, 10, false)])
            let newer = session(3, sets: [(60, 5, 5, true), (60, 5, 5, true)])
            let points = ProgressiveOverload.volumeHistory(sessions: [older, newer], exerciseCode: "bench")
            #expect(points.map(\.volume) == [600, 500])
        }

        @Test func theStepFollowsTheSetting() async throws {
            try await withTestStore { store in
                #expect(ProgressiveOverload.stepKg == 2.5)
                store.defaults.set(5.0, forKey: ProgressiveOverload.stepKey)
                #expect(ProgressiveOverload.stepKg == 5)
            }
        }
    }
}
