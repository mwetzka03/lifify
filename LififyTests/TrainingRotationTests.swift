import Foundation
import LififyChallenges
import LififyCore
@testable import LififyHealth
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Open plans of a weekly rotation follow the rested muscles, and similar plans never follow each other.
    @Suite("Training rotation")
    @MainActor
    struct TrainingRotationTests {
        /// The target muscles of the test exercises.
        private let muscles: (String) -> [String] = {
            [
                "bench": ["pectorals", "triceps"], "row": ["upper back"], "pulldown": ["lats"],
                "squat": ["quads", "glutes"], "curl": ["biceps"], "dips": ["triceps"],
            ][$0] ?? []
        }

        /// A plan with one set per exercise code.
        private func plan(_ name: String, _ codes: [String]) -> WorkoutPlan {
            WorkoutPlan(name: name, exercises: codes.map { WorkoutPlanExercise(code: $0, name: $0, sets: [WorkoutPlanSet(weightKg: 20)]) })
        }

        /// A session of a plan with every set completed, finished at a moment.
        private func session(_ plan: WorkoutPlan, _ finished: Date) -> WorkoutSession {
            var session = WorkoutSession(plan: plan, now: finished.addingTimeInterval(-3_600))
            session.finishedAt = finished
            for index in session.exercises.indices {
                for set in session.exercises[index].sets.indices { session.exercises[index].sets[set].completed = true }
            }
            return session
        }

        /// One rotation of the plans on evening events of the week of 16 March 2026, in the order given.
        private func week(_ plans: [WorkoutPlan], days: [Int], sessions: [WorkoutSession]) -> [TrainingAgendaItem] {
            let challenge = UUID()
            plans.forEach { WorkoutLinkStore.link(planID: $0.id, challengeID: challenge) }
            let events = days.map { day in
                let event = ChallengeCalendarEvent(title: "Sport", startDate: date(2026, 3, day, 18), endDate: date(2026, 3, day, 19))
                event.linkedChallengeID = challenge
                return event
            }
            return TrainingAgenda.items(events: events, plans: plans, sessions: sessions, from: date(2026, 3, 16), to: date(2026, 3, 23), muscles: muscles)
        }

        @Test func aSimilarUpperBodyPlanDoesNotFollowRightAfterTheOther() async throws {
            try await withTestStore { _ in
                // Alphabetically "B Upper" would follow "A Upper"; the legs plan goes between them.
                let upperA = plan("A Upper", ["bench", "row"])
                let upperB = plan("B Upper", ["bench", "pulldown"])
                let legs = plan("C Legs", ["squat"])
                let sessions = [session(legs, date(2026, 3, 2, 19)), session(upperA, date(2026, 3, 16, 19))]
                let items = week([upperA, upperB, legs], days: [16, 18, 20], sessions: sessions)
                #expect(items.map(\.planName) == ["A Upper", "C Legs", "B Upper"])
                #expect(items.map(\.isDone) == [true, false, false])
            }
        }

        @Test func plansWithTheLongestRestedMusclesComeFirstAndUnknownMusclesLast() async throws {
            try await withTestStore { _ in
                let abs = plan("Abs", ["plank"])
                let legs = plan("Legs", ["squat"])
                let pull = plan("Pull", ["row", "curl"])
                let push = plan("Push", ["bench"])
                let sessions = [
                    session(pull, date(2026, 3, 5, 19)), session(legs, date(2026, 3, 10, 19)), session(push, date(2026, 3, 13, 19)),
                ]
                let items = week([abs, legs, pull, push], days: [16, 17, 18, 19], sessions: sessions)
                #expect(items.map(\.planName) == ["Pull", "Legs", "Push", "Abs"])
            }
        }

        @Test func eachFutureSlotCountsItsMusclesAsTrainedForTheNextPick() async throws {
            try await withTestStore { _ in
                // Without the simulation "Back" (triceps 20 days, back 18 days) would come before "Legs" (10 days).
                let chest = plan("Chest", ["bench"])
                let back = plan("Back", ["dips", "row"])
                let legs = plan("Legs", ["squat"])
                let sessions = [
                    session(chest, date(2026, 2, 24, 19)), session(plan("Rows", ["row"]), date(2026, 2, 26, 19)),
                    session(legs, date(2026, 3, 6, 19)),
                ]
                let items = week([chest, back, legs], days: [16, 18, 20], sessions: sessions)
                #expect(items.map(\.planName) == ["Chest", "Legs", "Back"])
            }
        }

        @Test func aSimilarPlanStillFollowsWhenNoOtherPlanIsOpen() async throws {
            try await withTestStore { _ in
                let upperA = plan("Upper A", ["bench", "row"])
                let upperB = plan("Upper B", ["bench", "pulldown"])
                let items = week([upperA, upperB], days: [16, 18], sessions: [session(upperA, date(2026, 3, 16, 19))])
                #expect(items.map(\.planName) == ["Upper A", "Upper B"])
                // Shared muscles count against the smaller set; exactly half is not similar, empty never is.
                #expect(TrainingRotation.isSimilar(["pectorals", "triceps", "upper back"], ["pectorals", "triceps", "lats"]))
                #expect(TrainingRotation.isSimilar(["triceps"], ["pectorals", "triceps", "upper back"]))
                #expect(!TrainingRotation.isSimilar(["pectorals", "triceps"], ["triceps", "lats"]))
                #expect(!TrainingRotation.isSimilar([], ["triceps"]))
            }
        }
    }
}
