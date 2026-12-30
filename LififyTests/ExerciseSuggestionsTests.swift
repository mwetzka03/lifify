import Foundation
import LififyCore
import LififyHealth
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Suggested exercises come from the other plans.
    @Suite("Exercise suggestions")
    struct ExerciseSuggestionsTests {
        private func plan(_ name: String, _ exercises: [(String, String)]) -> WorkoutPlan {
            WorkoutPlan(name: name, exercises: exercises.map { WorkoutPlanExercise(code: $0.0, name: $0.1) })
        }

        @Test func mostUsedComeFirstThenByName() {
            let plans = [
                plan("A", [("bench", "Bench Press"), ("row", "Row")]),
                plan("B", [("bench", "Bench Press"), ("squat", "Squat")]),
                plan("C", [("curl", "Curl")])
            ]
            #expect(ExerciseSuggestions.suggestions(from: plans).map(\.name) == ["Bench Press", "Curl", "Row", "Squat"])
        }

        @Test func aDoubleInOnePlanCountsOnceAndExcludedCodesAreLeftOut() {
            let plans = [plan("A", [("bench", "Bench Press"), ("bench", "Bench Press"), ("row", "Row")])]
            #expect(ExerciseSuggestions.suggestions(from: plans, excluding: ["row"]).map(\.code) == ["bench"])
            let two = plans + [plan("B", [("row", "Row")])]
            #expect(ExerciseSuggestions.suggestions(from: two).map(\.code) == ["row", "bench"])
        }

        @Test func customExercisesAreSuggested() {
            let plans = [plan("A", [("MANUAL-1", "My Move")])]
            #expect(ExerciseSuggestions.suggestions(from: plans).map(\.code) == ["MANUAL-1"])
        }

        @Test func theLimitIsRespected() {
            let plans = [plan("A", [("a", "A"), ("b", "B"), ("c", "C")])]
            #expect(ExerciseSuggestions.suggestions(from: plans, limit: 2).count == 2)
            #expect(ExerciseSuggestions.suggestions(from: plans, limit: 0).isEmpty)
        }
    }
}
