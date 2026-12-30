import Foundation
import LififyCore

/// Suggests exercises from the person's existing training plans, so they can be added quickly to a
/// new plan or a running training.
public enum ExerciseSuggestions {
    /// The exercises of the given plans, most used first.
    ///
    /// An exercise counts once per plan. Ties are sorted by name, so the order is stable. Exercises
    /// without a name are skipped.
    ///
    /// - Parameters:
    ///   - plans: The plans to take exercises from.
    ///   - excluding: Codes that are already in the plan or training and must not be suggested again.
    ///   - limit: The most suggestions to return.
    /// - Returns: One entry per exercise code, in the form the exercise search returns.
    public static func suggestions(
        from plans: [WorkoutPlan],
        excluding codes: Set<String> = [],
        limit: Int = 12
    ) -> [WorkoutExerciseInfo] {
        var names: [String: String] = [:]
        var uses: [String: Int] = [:]
        for plan in plans {
            var seen = Set<String>()
            for exercise in plan.exercises {
                let name = exercise.name.trimmingCharacters(in: .whitespaces)
                guard !codes.contains(exercise.code), !name.isEmpty, seen.insert(exercise.code).inserted else { continue }
                names[exercise.code] = names[exercise.code] ?? exercise.name
                uses[exercise.code, default: 0] += 1
            }
        }
        let ranked = uses.keys.sorted { a, b in
            if uses[a] != uses[b] { return uses[a, default: 0] > uses[b, default: 0] }
            let order = (names[a] ?? "").localizedCaseInsensitiveCompare(names[b] ?? "")
            return order == .orderedSame ? a < b : order == .orderedAscending
        }
        return ranked.prefix(max(limit, 0)).map {
            WorkoutExerciseInfo(id: $0, code: $0, name: names[$0] ?? "", detail: "", muscle: "")
        }
    }
}
