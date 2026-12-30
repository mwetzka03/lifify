import Foundation
import LififyCore
import LififyHealth
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The prefilled start weight is the usual weight; a lighter last session only holds, and never suggests an increase.
    @Suite("Workout start weight")
    @MainActor
    struct WorkoutStartWeightTests {
        private let code = "dumbbell-incline-bench-press"

        /// A finished session with one exercise whose sets carry the given weights, all reps reached.
        private func session(_ day: Int, weights: [Double]) -> WorkoutSession {
            var session = WorkoutSession(plan: WorkoutPlan(name: "Oberkörper A"), now: date(2026, 11, day))
            session.finishedAt = date(2026, 11, day, 13)
            session.exercises = [WorkoutSessionExercise(code: code, name: "Schrägbank", restSeconds: 120, sets: weights.map {
                WorkoutSessionSet(weightKg: $0, reps: 8, completed: true, targetWeightKg: $0, targetReps: 8)
            })]
            return session
        }

        /// Four earlier sessions at 24/26/26 and a last one with 24 on every set.
        private var history: [WorkoutSession] {
            (1...4).map { session($0, weights: [24, 26, 26]) } + [session(10, weights: [24, 24, 24])]
        }

        @Test func aLighterLastSessionHoldsTheLastWeight() {
            let next = ProgressiveOverload.suggestion(sessions: history, exerciseCode: code, step: 2.5)
            #expect(next == .init(weightKg: 24, lastWeightKg: 24, reason: .hold))
            #expect(next?.changesWeight == false)
        }

        @Test func theFrequentWeightIsHigherThanTheLastOne() {
            let frequent = (0..<3).map { WorkoutProgress.frequentWeight(sessions: history, exerciseCode: code, setIndex: $0) }
            #expect(frequent == [24, 26, 26])
        }

        @Test func theStartWeightIsTheFrequentWeightPerSet() {
            let starts = (0..<3).map { WorkoutProgress.startWeight(sessions: history, exerciseCode: code, setIndex: $0) }
            #expect(starts == [24, 26, 26])
        }

        @Test func aLighterFrequentWeightStaysTheStart() {
            let sessions = (1...4).map { session($0, weights: [20]) } + [session(10, weights: [22])]
            #expect(WorkoutProgress.startWeight(sessions: sessions, exerciseCode: code, setIndex: 0) == 20)
            let next = ProgressiveOverload.suggestion(sessions: sessions, exerciseCode: code, step: 2.5)
            // Only one session at 22 kg: hold, the three-session rule counts at the new weight.
            #expect(next == .init(weightKg: 22, lastWeightKg: 22, reason: .hold))
        }

        @Test func withoutHistoryThereIsNoStartWeight() {
            #expect(WorkoutProgress.startWeight(sessions: [], exerciseCode: code, setIndex: 0) == nil)
        }
    }
}
