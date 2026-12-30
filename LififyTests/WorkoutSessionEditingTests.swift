import Foundation
import LififyCore
import LififyHealth
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Reordering and adding exercises in a running session changes only that session.
    @Suite("Workout session editing")
    @MainActor
    struct WorkoutSessionEditingTests {
        private func plan() -> WorkoutPlan {
            var plan = WorkoutPlan(name: "Push")
            plan.exercises = ["a", "b", "c"].map {
                WorkoutPlanExercise(code: $0, name: $0.uppercased(), restSeconds: 60, sets: [WorkoutPlanSet(weightKg: 50, reps: 8), WorkoutPlanSet(weightKg: 50, reps: 8)])
            }
            return plan
        }

        @Test func movingKeepsTheSetIDs() {
            let plan = plan()
            var session = WorkoutSession(plan: plan, now: date(2026, 12, 1))
            let before = Dictionary(uniqueKeysWithValues: session.exercises.map { ($0.code, $0.sets.map(\.id)) })
            WorkoutSessionEditing.moveExercises(in: &session, from: IndexSet(integer: 0), to: 3)
            #expect(session.exercises.map(\.code) == ["b", "c", "a"])
            for exercise in session.exercises { #expect(exercise.sets.map(\.id) == before[exercise.code]) }
            WorkoutSessionEditing.moveExercises(in: &session, from: IndexSet(integer: 2), to: 0)
            #expect(session.exercises.map(\.code) == ["a", "b", "c"])
            WorkoutSessionEditing.moveExercises(in: &session, from: IndexSet(integer: 0), to: 1)
            #expect(session.exercises.map(\.code) == ["a", "b", "c"])
            WorkoutSessionEditing.moveExercises(in: &session, from: IndexSet(integer: 9), to: 0)
            #expect(session.exercises.map(\.code) == ["a", "b", "c"])
        }

        @Test func appendingGivesDefaultSetsAndTheirIDs() {
            var session = WorkoutSession(plan: plan(), now: date(2026, 12, 1))
            let info = WorkoutExerciseInfo(id: "x", code: "curl", name: "Curl", detail: "", muscle: "biceps")
            let ids = WorkoutSessionEditing.appendExercise(info, to: &session)
            let added = session.exercises.last
            #expect(session.exercises.count == 4)
            #expect(added?.code == "curl")
            #expect(added?.sets.map(\.id) == ids)
            #expect(ids.count == 3 && Set(ids).count == 3)
            #expect(added?.restSeconds == 90)
            #expect(added?.sets.allSatisfy { !$0.completed && $0.targetReps == 8 && $0.weightKg == 0 } == true)
        }

        @Test func theLiveActivityFollowsTheNewOrder() {
            var session = WorkoutSession(plan: plan(), now: date(2026, 12, 1))
            #expect(WorkoutActivityProgress.state(of: session, restEndsAt: nil).exercise == "A")
            WorkoutSessionEditing.moveExercises(in: &session, from: IndexSet(integer: 2), to: 0)
            #expect(WorkoutActivityProgress.state(of: session, restEndsAt: nil).exercise == "C")
            let info = WorkoutExerciseInfo(id: "x", code: "curl", name: "Curl", detail: "", muscle: "biceps")
            for index in session.exercises.indices {
                for setIndex in session.exercises[index].sets.indices { session.exercises[index].sets[setIndex].completed = true }
            }
            WorkoutSessionEditing.appendExercise(info, to: &session)
            #expect(WorkoutActivityProgress.state(of: session, restEndsAt: nil).exercise == "Curl")
        }

        @Test func thePlanStaysUntouched() {
            let plan = plan()
            var session = WorkoutSession(plan: plan, now: date(2026, 12, 1))
            WorkoutSessionEditing.moveExercises(in: &session, from: IndexSet(integer: 0), to: 3)
            WorkoutSessionEditing.appendExercise(WorkoutExerciseInfo(id: "x", code: "curl", name: "Curl", detail: "", muscle: "biceps"), to: &session)
            session.exercises.removeAll { $0.code == "b" }
            #expect(plan.exercises.map(\.code) == ["a", "b", "c"])
        }
    }
}
