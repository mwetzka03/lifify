import Foundation
import LififyCore

/// One muscle group's training in a week and when it was last trained.
public struct MuscleVolumeLine: Identifiable, Equatable, Sendable {
    /// The catalog's English name, such as "pectorals".
    public let muscle: String
    /// Completed sets this week.
    public let sets: Int
    /// Weight × reps of those sets, in kilograms.
    public let volumeKg: Double
    /// The last day with a completed set for the muscle.
    public let lastTrained: Date

    public var id: String { muscle }
}

/// The weekly volume per muscle group, and the muscles not trained for a long time.
///
/// Each completed set counts fully for every target muscle of its exercise in the catalog.
/// Exercises outside the catalog have no muscles and are left out.
public enum MuscleVolume {
    /// Days without a set after which a muscle counts as long untrained.
    public static let untrainedDays = 14
    /// Cardio is not a muscle group.
    static let ignored: Set<String> = ["cardiovascular system"]

    /// The muscles trained in the week of a day, most sets first.
    ///
    /// - Parameters:
    ///   - sessions: All finished sessions.
    ///   - day: A day of the week to show; weeks start as the calendar says.
    ///   - muscles: The target muscles of an exercise code.
    ///   - calendar: The calendar that defines the week.
    /// - Returns: One line per muscle trained in that week.
    public static func week(of day: Date, sessions: [WorkoutSession], muscles: (String) -> [String], calendar: Calendar = .current) -> [MuscleVolumeLine] {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: day) else { return [] }
        let last = lastTrained(sessions: sessions, muscles: muscles)
        var sets: [String: Int] = [:]
        var volume: [String: Double] = [:]
        for session in sessions where week.contains(session.finishedAt) {
            for exercise in session.exercises {
                let done = exercise.sets.filter(\.completed)
                guard !done.isEmpty else { continue }
                for muscle in trained(muscles(exercise.code)) {
                    sets[muscle, default: 0] += done.count
                    volume[muscle, default: 0] += WorkoutProgress.volume(of: done)
                }
            }
        }
        return sets.keys.map { muscle in
            MuscleVolumeLine(muscle: muscle, sets: sets[muscle] ?? 0, volumeKg: volume[muscle] ?? 0, lastTrained: last[muscle] ?? day)
        }
        .sorted { $0.sets == $1.sets ? $0.muscle < $1.muscle : $0.sets > $1.sets }
    }

    /// Muscles trained before but not in the last ``untrainedDays`` days, longest ago first.
    public static func untrained(sessions: [WorkoutSession], muscles: (String) -> [String], now: Date, calendar: Calendar = .current) -> [(muscle: String, days: Int)] {
        let today = calendar.startOfDay(for: now)
        return lastTrained(sessions: sessions, muscles: muscles).compactMap { muscle, date in
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: today).day ?? 0
            return days >= untrainedDays ? (muscle, days) : nil
        }
        .sorted { $0.days == $1.days ? $0.muscle < $1.muscle : $0.days > $1.days }
    }

    /// The German or English name of a catalog muscle.
    public static func name(_ muscle: String) -> String {
        let german: [String: String] = [
            "abdominals": "Bauch", "pectorals": "Brust", "glutes": "Gesäß", "biceps": "Bizeps",
            "triceps": "Trizeps", "deltoids": "Schultern", "upper back": "Oberer Rücken",
            "latissimus dorsi": "Latissimus", "calves": "Waden", "quadriceps": "Oberschenkel vorn",
            "forearms": "Unterarme", "hamstrings": "Oberschenkel hinten", "erector spinae": "Unterer Rücken",
            "trapezius": "Nacken", "abductors": "Abduktoren", "serratus anterior": "Sägemuskel",
            "adductors": "Adduktoren", "levator scapulae": "Schulterblattheber"
        ]
        let english = muscle.prefix(1).uppercased() + muscle.dropFirst()
        return L(german[muscle] ?? english, english)
    }

    /// The last day each muscle had a completed set.
    private static func lastTrained(sessions: [WorkoutSession], muscles: (String) -> [String]) -> [String: Date] {
        var last: [String: Date] = [:]
        for session in sessions {
            for exercise in session.exercises where exercise.sets.contains(where: \.completed) {
                for muscle in trained(muscles(exercise.code)) where (last[muscle] ?? .distantPast) < session.finishedAt {
                    last[muscle] = session.finishedAt
                }
            }
        }
        return last
    }

    /// The muscles that count, without cardio and duplicates.
    private static func trained(_ muscles: [String]) -> [String] {
        Array(Set(muscles.filter { !ignored.contains($0) }))
    }
}

extension ExerciseCatalog {
    /// The target muscles of an exercise code, empty outside the catalog.
    public static func muscles(code: String) -> [String] {
        exercise(id: code)?.targetMuscles ?? []
    }
}
