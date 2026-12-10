import Foundation
import LififyCore

/// Suggests the next weight of an exercise and tracks its training volume.
public enum ProgressiveOverload {
    public static let stepKey = "lifify.overloadStepKg"
    public static let defaultStepKg = 2.5

    /// Why the suggested weight is what it is.
    public enum Reason: Equatable, Sendable {
        /// Every target was reached: one step more.
        case raised
        /// Every target was reached with three or more reps in reserve: two steps more.
        case raisedTwice
        /// Hold the weight: a target was missed, or the last sets left no rep in reserve.
        case hold
        /// The exercise stalled for three sessions: a lighter week.
        case deload
    }

    /// The next weight, based on the last session with this exercise.
    public struct Suggestion: Equatable {
        public let weightKg: Double
        public let lastWeightKg: Double
        public let reason: Reason

        /// Whether the weight goes up.
        public var raised: Bool { reason == .raised || reason == .raisedTwice }

        /// Creates a suggestion.
        public init(weightKg: Double, lastWeightKg: Double, reason: Reason) {
            self.weightKg = weightKg
            self.lastWeightKg = lastWeightKg
            self.reason = reason
        }
    }

    /// The sessions without progress after which a lighter week is suggested.
    public static let stallSessions = 3
    /// The share of the weight a lighter week keeps.
    public static let deloadFactor = 0.9

    /// The volume of an exercise in one session.
    public struct VolumePoint: Identifiable, Equatable {
        public let id: UUID
        public let date: Date
        public let volume: Double
    }

    /// The chosen weight step, or the default.
    public static var stepKg: Double {
        let stored = AppDefaults.store.object(forKey: stepKey) as? Double ?? defaultStepKg
        return stored > 0 ? stored : defaultStepKg
    }

    /// Suggests the next weight from the last session with the exercise.
    ///
    /// Every target reached means one step more; with reps in reserve entered, three or more on
    /// every set mean two steps and none on any set means holding. A missed target holds the
    /// weight, and after ``stallSessions`` sessions without progress a lighter week follows.
    ///
    /// - Parameters:
    ///   - sessions: All finished sessions.
    ///   - exerciseCode: The exercise.
    ///   - step: The weight increase.
    /// - Returns: The suggestion, or `nil` without a weighted set in the history.
    public static func suggestion(sessions: [WorkoutSession], exerciseCode: String, step: Double) -> Suggestion? {
        let history = setHistory(sessions: sessions, exerciseCode: exerciseCode)
        guard let sets = history.first else { return nil }
        let last = topWeight(sets)
        guard last > 0 else { return nil }
        if isStalled(history) {
            return Suggestion(weightKg: deloadWeight(last, step: step), lastWeightKg: last, reason: .deload)
        }
        let reason = reason(for: sets)
        let steps = reason == .raisedTwice ? 2.0 : (reason == .raised ? 1.0 : 0)
        return Suggestion(weightKg: WorkoutFormat.rounded(last + steps * step), lastWeightKg: last, reason: reason)
    }

    /// Raise, raise twice, or hold, from the targets and the reps in reserve of the last sets.
    static func reason(for sets: [WorkoutSessionSet]) -> Reason {
        guard reachedAll(sets) else { return .hold }
        let reserves = sets.compactMap(\.repsInReserve)
        guard reserves.count == sets.count, let lowest = reserves.min() else { return .raised }
        if lowest >= 3 { return .raisedTwice }
        return lowest == 0 ? .hold : .raised
    }

    /// Whether the newest sessions kept the same top weight and none of them reached every target.
    static func isStalled(_ history: [[WorkoutSessionSet]]) -> Bool {
        guard history.count >= stallSessions else { return false }
        let recent = history.prefix(stallSessions)
        let weights = Set(recent.map(topWeight))
        return weights.count == 1 && !recent.contains(where: reachedAll)
    }

    /// Whether every set was completed with its target reps.
    static func reachedAll(_ sets: [WorkoutSessionSet]) -> Bool {
        sets.allSatisfy { $0.completed && $0.reps >= $0.targetReps }
    }

    /// The lighter week's weight: about 90 % of the last, rounded down to the step.
    static func deloadWeight(_ last: Double, step: Double) -> Double {
        guard step > 0 else { return WorkoutFormat.rounded(last * deloadFactor) }
        return WorkoutFormat.rounded(max(step, (last * deloadFactor / step).rounded(.down) * step))
    }

    /// The heaviest completed set.
    private static func topWeight(_ sets: [WorkoutSessionSet]) -> Double {
        WorkoutFormat.rounded(sets.filter(\.completed).map(\.weightKg).max() ?? 0)
    }

    /// Lists the volume of an exercise per session, newest first.
    ///
    /// - Parameters:
    ///   - sessions: All finished sessions.
    ///   - exerciseCode: The exercise.
    ///   - limit: The maximum number of sessions.
    /// - Returns: Sessions in which the exercise has completed sets.
    public static func volumeHistory(sessions: [WorkoutSession], exerciseCode: String, limit: Int = 6) -> [VolumePoint] {
        let points = WorkoutProgress.sessionsNewestFirst(sessions).compactMap { session -> VolumePoint? in
            guard let exercise = session.exercises.first(where: { $0.code == exerciseCode }),
                  exercise.sets.contains(where: \.completed)
            else { return nil }
            return VolumePoint(id: session.id, date: session.finishedAt, volume: WorkoutProgress.volume(of: exercise))
        }
        return Array(points.prefix(limit))
    }

    /// The sets of each session in which the exercise was performed, newest first.
    private static func setHistory(sessions: [WorkoutSession], exerciseCode: String) -> [[WorkoutSessionSet]] {
        WorkoutProgress.sessionsNewestFirst(sessions).compactMap { session in
            guard let exercise = session.exercises.first(where: { $0.code == exerciseCode }),
                  exercise.sets.contains(where: \.completed) else { return nil }
            return exercise.sets
        }
    }
}
