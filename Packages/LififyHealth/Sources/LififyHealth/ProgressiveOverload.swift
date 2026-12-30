import Foundation
import LififyCore

/// Suggests the next weight of an exercise and tracks its training volume.
public enum ProgressiveOverload {
    public static let stepKey = "lifify.overloadStepKg"
    public static let defaultStepKg = 2.5

    /// Why the suggested weight is what it is.
    public enum Reason: Equatable, Sendable {
        /// The last three sessions kept the same top weight with every target rep on every set: one step more.
        case raised
        /// Hold the weight at the last session's top weight.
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
        public var raised: Bool { reason == .raised }

        /// Whether the suggestion is worth a row of its own: only an increase or a lighter week
        /// differs from holding the weight.
        public var changesWeight: Bool { raised || reason == .deload }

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

    /// Suggests the next weight of an exercise from its history.
    ///
    /// 1. After ``stallSessions`` sessions without progress a lighter week wins.
    /// 2. The weight goes up one step only if the last ``stallSessions`` sessions all had the same
    ///    top weight and every target rep was reached on every set at that weight. After the person
    ///    went down in weight, the count starts again at the new weight.
    /// 3. In every other case the weight stays at the last top weight.
    ///
    /// Reps in reserve play no role.
    ///
    /// - Parameters:
    ///   - history: The sets of each session with the exercise, newest first.
    ///   - step: The weight increase.
    /// - Returns: The suggestion, or `nil` without a weighted set in the history.
    public static func next(history: [[WorkoutSessionSet]], step: Double) -> Suggestion? {
        guard let sets = history.first else { return nil }
        let last = topWeight(sets)
        guard last > 0 else { return nil }
        if isStalled(history) {
            return Suggestion(weightKg: deloadWeight(last, step: step), lastWeightKg: last, reason: .deload)
        }
        guard earnedIncrease(history: history, last: last) else {
            return Suggestion(weightKg: last, lastWeightKg: last, reason: .hold)
        }
        return Suggestion(weightKg: WorkoutFormat.rounded(last + step), lastWeightKg: last, reason: .raised)
    }

    /// Suggests the next weight of an exercise from the finished sessions.
    ///
    /// - Parameters:
    ///   - sessions: All finished sessions.
    ///   - exerciseCode: The exercise.
    ///   - step: The weight increase.
    /// - Returns: The suggestion from ``next(history:step:)``, or `nil` without history.
    public static func suggestion(sessions: [WorkoutSession], exerciseCode: String, step: Double) -> Suggestion? {
        next(history: setHistory(sessions: sessions, exerciseCode: exerciseCode), step: step)
    }

    /// Whether an increase is earned: the last ``stallSessions`` sessions all had `last` as top weight
    /// and reached every target rep on every set at that weight.
    static func earnedIncrease(history: [[WorkoutSessionSet]], last: Double) -> Bool {
        let recent = history.prefix(stallSessions)
        guard recent.count == stallSessions else { return false }
        return recent.allSatisfy { sets in
            guard abs(topWeight(sets) - last) < 0.001 else { return false }
            let atTop = sets.filter { WorkoutFormat.rounded($0.weightKg) + 0.001 >= last }
            return !atTop.isEmpty && reachedAll(atTop)
        }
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
