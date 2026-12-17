import Foundation
import LififyChallenges
import LififyCore

/// Calculates progress, records, and grades of training.
public enum WorkoutProgress {
    /// Finds the most frequent recent weight.
    public static func frequentWeight(weightsNewestFirst: [[Double]], limit: Int = 5) -> Double? {
        let sample = weightsNewestFirst.prefix(limit).flatMap { $0.map(WorkoutFormat.rounded) }
        guard !sample.isEmpty else { return nil }
        var counts: [Double: Int] = [:]
        for weight in sample {
            counts[weight, default: 0] += 1
        }
        let best = counts.values.max() ?? 0
        let winners = Set(counts.filter { $0.value == best }.map(\.key))
        return sample.first { winners.contains($0) }
    }

    /// Says whether all planned sets were met.
    public static func metPlan(_ sets: [WorkoutSessionSet]) -> Bool {
        guard !sets.isEmpty else { return false }
        return sets.allSatisfy { set in
            set.completed
                && WorkoutFormat.rounded(set.weightKg) + 0.001 >= WorkoutFormat.rounded(set.targetWeightKg)
                && set.reps >= set.targetReps
        }
    }

    /// Sorts sessions, newest first.
    public static func sessionsNewestFirst(_ sessions: [WorkoutSession]) -> [WorkoutSession] {
        sessions.sorted { $0.finishedAt > $1.finishedAt }
    }

    /// Finds the last performance of an exercise.
    public static func previousPerformance(
        sessions: [WorkoutSession],
        exerciseCode: String,
        setIndex: Int
    ) -> (weight: Double, reps: Int)? {
        for session in sessionsNewestFirst(sessions) {
            guard let exercise = session.exercises.first(where: { $0.code == exerciseCode }),
                  exercise.sets.indices.contains(setIndex)
            else { continue }
            let set = exercise.sets[setIndex]
            guard set.completed else { continue }
            return (set.weightKg, set.reps)
        }
        return nil
    }

    /// Finds an exercise's most frequent weight.
    public static func frequentWeight(
        sessions: [WorkoutSession],
        exerciseCode: String,
        setIndex: Int,
        limit: Int = 5
    ) -> Double? {
        let weights = sessionsNewestFirst(sessions).compactMap { session -> [Double]? in
            guard let exercise = session.exercises.first(where: { $0.code == exerciseCode }),
                  exercise.sets.indices.contains(setIndex)
            else { return nil }
            let set = exercise.sets[setIndex]
            guard set.completed else { return nil }
            return [set.weightKg]
        }
        return frequentWeight(weightsNewestFirst: weights, limit: limit)
    }

    /// The weight a set starts with: its frequent weight.
    ///
    /// This matches ``ProgressiveOverload/next(history:usualWeight:step:)``: a last session lighter
    /// than the usual weight suggests the usual weight, and an increase is only offered as a
    /// separate suggestion, never prefilled. Without a frequent weight the last one is used, and
    /// without history there is no value.
    ///
    /// - Parameters:
    ///   - sessions: All finished sessions.
    ///   - exerciseCode: The exercise.
    ///   - setIndex: The set's position.
    /// - Returns: The starting weight, or `nil` without a completed earlier set.
    public static func startWeight(sessions: [WorkoutSession], exerciseCode: String, setIndex: Int) -> Double? {
        guard let last = previousPerformance(sessions: sessions, exerciseCode: exerciseCode, setIndex: setIndex)?.weight
        else { return nil }
        let frequent = frequentWeight(sessions: sessions, exerciseCode: exerciseCode, setIndex: setIndex) ?? last
        return WorkoutFormat.rounded(frequent)
    }

    /// Says whether the last session allows a heavier weight.
    public static func readyToProgress(sessions: [WorkoutSession], planID: UUID, exerciseCode: String) -> Bool {
        let relevant = sessionsNewestFirst(sessions).filter { $0.planID == planID }
        guard relevant.count >= 3 else { return false }
        return relevant.prefix(3).allSatisfy { session in
            guard let exercise = session.exercises.first(where: { $0.code == exerciseCode }) else { return false }
            return metPlan(exercise.sets)
        }
    }

    /// Sums the volume of completed sets.
    public static func volume(of sets: [WorkoutSessionSet]) -> Double {
        sets.filter(\.completed).reduce(0) { $0 + $1.weightKg * Double($1.reps) }
    }

    /// Sums the volume of an exercise.
    public static func volume(of exercise: WorkoutSessionExercise) -> Double {
        volume(of: exercise.sets)
    }

    /// Sums the volume of a session.
    public static func volume(of session: WorkoutSession) -> Double {
        session.performedExercises.reduce(0) { $0 + volume(of: $1) }
    }

    /// Formats a volume.
    public static func volumeText(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "de_DE")
        formatter.maximumFractionDigits = 0
        formatter.minimumFractionDigits = 0
        let number = formatter.string(from: NSNumber(value: value.rounded())) ?? "\(Int(value.rounded()))"
        return "\(number) kg"
    }

    /// Says whether a set beats all earlier sets.
    public static func isPersonalRecord(
        set: WorkoutSessionSet,
        exerciseCode: String,
        session: WorkoutSession,
        sessions: [WorkoutSession]
    ) -> Bool {
        guard set.completed else { return false }
        var bestWeight = 0.0
        var bestReps = 0
        var sawEarlier = false
        for past in sessions where past.id != session.id && past.finishedAt < session.finishedAt {
            guard let exercise = past.exercises.first(where: { $0.code == exerciseCode }) else { continue }
            for pastSet in exercise.sets where pastSet.completed {
                let weight = WorkoutFormat.rounded(pastSet.weightKg)
                if !sawEarlier || weight > bestWeight + 0.001 {
                    bestWeight = weight
                    bestReps = pastSet.reps
                    sawEarlier = true
                } else if abs(weight - bestWeight) < 0.001 {
                    bestReps = max(bestReps, pastSet.reps)
                }
            }
        }
        guard sawEarlier else { return false }
        let weight = WorkoutFormat.rounded(set.weightKg)
        if weight > bestWeight + 0.001 { return true }
        return abs(weight - bestWeight) < 0.001 && set.reps > bestReps
    }

    /// Lists the records of a session.
    public static func personalRecords(in session: WorkoutSession, sessions: [WorkoutSession]) -> [WorkoutPersonalRecord] {
        session.performedExercises.flatMap { exercise in
            exercise.sets.compactMap { set -> WorkoutPersonalRecord? in
                guard isPersonalRecord(set: set, exerciseCode: exercise.code, session: session, sessions: sessions) else { return nil }
                return WorkoutPersonalRecord(
                    setID: set.id,
                    exerciseCode: exercise.code,
                    exerciseName: exercise.name,
                    weightKg: set.weightKg,
                    reps: set.reps
                )
            }
        }
    }

    /// Grades a session against earlier ones.
    public static func grade(of session: WorkoutSession, comparedWith sessions: [WorkoutSession]) -> WorkoutGrade {
        let previous = sessions
            .filter { $0.planID == session.planID && $0.id != session.id && $0.finishedAt < session.finishedAt }
            .sorted { $0.finishedAt > $1.finishedAt }
            .prefix(3)
        guard !previous.isEmpty else { return .strong }
        let baseline = previous.reduce(0) { $0 + volume(of: $1) } / Double(previous.count)
        guard baseline > 0 else { return .strong }
        let ratio = volume(of: session) / baseline
        if ratio < 0.9 { return .weak }
        if ratio <= 1.1 { return .average }
        return .strong
    }

    /// Picks a motivating line for a grade.
    public static func motivation(for grade: WorkoutGrade, seed: Int) -> String {
        let lines: [String]
        switch grade {
        case .weak:
            lines = [
                Strings.Health.thatWasSoft,
                Strings.Health.moreExcuseThanIron,
                Strings.Health.weakGetUp
            ]
        case .average:
            lines = [
                Strings.Health.thereIsMoreInYou,
                Strings.Health.solidStillNotEnough,
                Strings.Health.notBadNotGood
            ]
        case .strong:
            lines = [
                Strings.Health.machineKeepGoing,
                Strings.Health.strongNowOneMore,
                Strings.Health.thatSHowItSDone
            ]
        }
        let index = Int(UInt(bitPattern: seed) % UInt(lines.count))
        return lines[index]
    }
}

/// How a session compares with earlier ones.
public enum WorkoutGrade {
    case weak
    case average
    case strong
}

/// One personal record.
public struct WorkoutPersonalRecord: Identifiable {
    public var setID: UUID
    public var exerciseCode: String
    public var exerciseName: String
    public var weightKg: Double
    public var reps: Int
    public var id: String { "\(exerciseCode)-\(setID.uuidString)" }

    public init(setID: UUID, exerciseCode: String, exerciseName: String, weightKg: Double, reps: Int) {
        self.setID = setID
        self.exerciseCode = exerciseCode
        self.exerciseName = exerciseName
        self.weightKg = weightKg
        self.reps = reps
    }
}
