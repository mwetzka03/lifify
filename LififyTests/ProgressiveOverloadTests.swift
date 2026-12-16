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

        @Test func beatingTheTargetRepsRaisesTheWeight() {
            let last = session(3, sets: [(60, 9, 8, true), (60, 10, 8, true)])
            let next = ProgressiveOverload.suggestion(sessions: [last], exerciseCode: "bench", step: 2.5)
            #expect(next == .init(weightKg: 62.5, lastWeightKg: 60, reason: .raised))
        }

        @Test func justReachingTheTargetOnceKeepsTheWeight() {
            let last = session(3, sets: [(60, 8, 8, true), (60, 8, 8, true)])
            #expect(ProgressiveOverload.suggestion(sessions: [last], exerciseCode: "bench", step: 2.5)?.reason == .hold)
        }

        @Test func threeSessionsWithEveryTargetRepRaiseTheWeight() {
            let three = (1...3).map { session($0, sets: [(60, 8, 8, true), (60, 8, 8, true)]) }
            let next = ProgressiveOverload.suggestion(sessions: three, exerciseCode: "bench", step: 2.5)
            #expect(next == .init(weightKg: 62.5, lastWeightKg: 60, reason: .raised))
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

        @Test func aLighterLastSessionSuggestsTheUsualWeightWithoutIncrease() {
            // Even with reps beaten at the lighter weight, rule 1 wins: back to the usual weight.
            let sets = [(24.0, 10, 8, true)]
            let history = [sets, [(26.0, 8, 8, true)], [(26.0, 8, 8, true)]].map { entry in
                entry.map { WorkoutSessionSet(weightKg: $0.0, reps: $0.1, completed: $0.3, targetWeightKg: $0.0, targetReps: $0.2) }
            }
            let next = ProgressiveOverload.next(history: history, usualWeight: 26, step: 2.5)
            #expect(next == .init(weightKg: 26, lastWeightKg: 24, reason: .frequent))
            #expect(next?.changesWeight == false)
        }

        @Test func aDeloadStillWinsOverTheUsualWeight() {
            let stalled = [session(1, reserve: nil, reps: 7), session(3, reserve: nil, reps: 6), session(5, reserve: nil, reps: 7)]
            let history = stalled.reversed().map { $0.exercises[0].sets }
            #expect(ProgressiveOverload.next(history: history, usualWeight: 70, step: 2.5)?.reason == .deload)
        }

        /// A session whose sets all carry the same reps in reserve.
        private func session(_ day: Int, reserve: Int?, reps: Int = 9) -> WorkoutSession {
            var built = session(day, sets: [(60, reps, 8, true), (60, reps, 8, true)])
            for index in built.exercises[0].sets.indices { built.exercises[0].sets[index].repsInReserve = reserve }
            return built
        }

        @Test func repsInReserveSteerTheIncrease() {
            let suggest = { (last: WorkoutSession) in ProgressiveOverload.suggestion(sessions: [last], exerciseCode: "bench", step: 2.5) }
            #expect(suggest(session(3, reserve: 3)) == .init(weightKg: 65, lastWeightKg: 60, reason: .raisedTwice))
            #expect(suggest(session(3, reserve: 1)) == .init(weightKg: 62.5, lastWeightKg: 60, reason: .raised))
            #expect(suggest(session(3, reserve: 0)) == .init(weightKg: 60, lastWeightKg: 60, reason: .hold))
            var partly = session(3, reserve: 4)
            partly.exercises[0].sets[1].repsInReserve = nil
            #expect(suggest(partly)?.reason == .raised)
        }

        @Test func threeStalledSessionsSuggestALighterWeek() {
            let stalled = [session(1, reserve: nil, reps: 7), session(3, reserve: nil, reps: 6), session(5, reserve: nil, reps: 7)]
            let next = ProgressiveOverload.suggestion(sessions: stalled, exerciseCode: "bench", step: 2.5)
            #expect(next == .init(weightKg: 52.5, lastWeightKg: 60, reason: .deload))
            let twoOnly = ProgressiveOverload.suggestion(sessions: Array(stalled.prefix(2)), exerciseCode: "bench", step: 2.5)
            #expect(twoOnly?.reason == .hold)
            let progressed = [session(1, reserve: nil, reps: 8)] + stalled.suffix(2)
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
            #expect(ProgressiveOverload.suggestion(sessions: [bench, other], exerciseCode: "bench", step: 5)?.weightKg == 55)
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
