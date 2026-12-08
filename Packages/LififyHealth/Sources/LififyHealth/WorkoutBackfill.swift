import Foundation
import LififyCore

/// Builds a training the person adds afterwards, from the plan's current values or their own.
public enum WorkoutBackfill {
    /// The usual length of this plan in minutes: the median of its last sessions, or 60.
    public static func usualMinutes(of plan: WorkoutPlan, sessions: [WorkoutSession]) -> Int {
        let lengths = sessions
            .filter { $0.planID == plan.id && $0.durationSeconds > 0 }
            .sorted { $0.finishedAt > $1.finishedAt }
            .prefix(5)
            .map { $0.durationSeconds / 60 }
            .sorted()
        guard !lengths.isEmpty else { return 60 }
        return max(lengths[lengths.count / 2], 1)
    }

    /// A finished session at the given time, with every set done.
    ///
    /// - Parameters:
    ///   - plan: The trained plan.
    ///   - start: When the training began.
    ///   - minutes: How long it took.
    ///   - exercises: The person's own values, or `nil` to take the plan's current weights and
    ///     repetitions, which already follow the last trainings.
    /// - Returns: The session to save; sets without repetitions do not count as done.
    public static func session(
        plan: WorkoutPlan,
        start: Date,
        minutes: Int,
        exercises: [WorkoutSessionExercise]? = nil
    ) -> WorkoutSession {
        var session = WorkoutSession(plan: plan, now: start)
        session.finishedAt = start.addingTimeInterval(TimeInterval(max(minutes, 1) * 60))
        if let exercises { session.exercises = exercises }
        for exercise in session.exercises.indices {
            for set in session.exercises[exercise].sets.indices {
                session.exercises[exercise].sets[set].completed = session.exercises[exercise].sets[set].reps > 0
            }
        }
        return session
    }
}
