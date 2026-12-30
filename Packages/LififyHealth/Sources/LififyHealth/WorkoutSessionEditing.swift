import Foundation
import LififyCore

/// Changes a running training session for this one training only.
///
/// The session is a copy of the plan, so every change here leaves the plan untouched. The finished
/// session keeps the new order and the added exercises in the history.
public enum WorkoutSessionEditing {
    /// The number of sets an added exercise starts with, like a new exercise in the plan editor.
    public static let defaultSetCount = 3
    /// The rest an added exercise starts with, in seconds.
    public static let defaultRestSeconds = 90
    /// The target reps of a set of an added exercise.
    public static let defaultReps = 8

    /// Moves exercises to a new position, with the meaning of `Array.move(fromOffsets:toOffset:)`.
    ///
    /// The exercises keep their ids and sets, so typed values and the rest timer stay attached.
    ///
    /// - Parameters:
    ///   - session: The running session.
    ///   - source: The positions of the exercises to move.
    ///   - destination: The position before which they are inserted, counted in the list before the move.
    public static func moveExercises(in session: inout WorkoutSession, from source: IndexSet, to destination: Int) {
        let valid = source.filter { session.exercises.indices.contains($0) }
        guard !valid.isEmpty else { return }
        let moved = valid.map { session.exercises[$0] }
        let before = valid.filter { $0 < destination }.count
        for index in valid.reversed() {
            session.exercises.remove(at: index)
        }
        let target = min(max(destination - before, 0), session.exercises.count)
        session.exercises.insert(contentsOf: moved, at: target)
    }

    /// Adds an exercise at the end of the session, with default sets.
    ///
    /// - Parameters:
    ///   - info: The exercise the search returned.
    ///   - session: The running session.
    /// - Returns: The ids of the new sets, so the screen can seed its weight and reps texts.
    @discardableResult
    public static func appendExercise(_ info: WorkoutExerciseInfo, to session: inout WorkoutSession) -> [UUID] {
        let sets = (0..<defaultSetCount).map { _ in
            WorkoutSessionSet(weightKg: 0, reps: defaultReps, targetWeightKg: 0, targetReps: defaultReps)
        }
        session.exercises.append(
            WorkoutSessionExercise(code: info.code, name: info.name, restSeconds: defaultRestSeconds, sets: sets)
        )
        return sets.map(\.id)
    }
}
