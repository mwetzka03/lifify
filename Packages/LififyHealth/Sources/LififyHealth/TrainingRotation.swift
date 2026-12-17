import Foundation
import LififyCore

/// Picks which open training plan fills the next calendar slot of a weekly rotation.
///
/// Plans whose muscles have rested longest come first. A plan that trains largely the same muscles
/// as the training before it never follows it directly, unless no other open plan is left. Each pick
/// counts as training at its slot date, so the next pick already sees those muscles as fresh.
struct TrainingRotation {
    /// Days assumed for a muscle that was never trained, so such plans rank first.
    static let neverTrainedDays = 10_000.0
    /// Above this share of shared muscles two plans count as similar.
    static let similarShare = 0.5

    /// The last moment each muscle was trained, including the picks made so far.
    private var lastTrained: [String: Date]
    /// The muscles of the training before the next slot.
    private var previous: Set<String>
    /// The target muscles of an exercise code.
    private let muscles: (String) -> [String]

    /// Starts from the finished sessions: their muscles' last training and the latest session's muscles.
    ///
    /// - Parameters:
    ///   - sessions: All finished sessions.
    ///   - muscles: The target muscles of an exercise code.
    init(sessions: [WorkoutSession], muscles: @escaping (String) -> [String]) {
        self.muscles = muscles
        lastTrained = MuscleVolume.lastTrained(sessions: sessions, muscles: muscles)
        let latest = sessions.max { $0.finishedAt < $1.finishedAt }
        let codes = latest?.exercises.filter { $0.sets.contains(where: \.completed) }.map(\.code) ?? []
        previous = Self.muscleSet(codes: codes, muscles: muscles)
    }

    /// Picks the plan for a slot and books its muscles as trained at the slot's date.
    ///
    /// - Parameters:
    ///   - open: The plans not yet given a slot this week.
    ///   - date: The start of the slot.
    /// - Returns: The plan for the slot, or `nil` when no plan is left.
    mutating func next(from open: [WorkoutPlan], at date: Date) -> WorkoutPlan? {
        let ranked = rank(open, at: date)
        guard let plan = ranked.first(where: { !Self.isSimilar(muscles(of: $0), previous) }) ?? ranked.first else { return nil }
        let trained = muscles(of: plan)
        trained.forEach { lastTrained[$0] = max(lastTrained[$0] ?? .distantPast, date) }
        previous = trained
        return plan
    }

    /// Orders plans by rest, longest first; plans without known muscles follow, each group by name.
    private func rank(_ plans: [WorkoutPlan], at date: Date) -> [WorkoutPlan] {
        let named = WorkoutPlan.alphabetical(plans)
        let scored = named.enumerated().map { (index: $0.offset, plan: $0.element, rest: rest(of: $0.element, at: date)) }
        return scored.sorted { lhs, rhs in
            switch (lhs.rest, rhs.rest) {
            case let (left?, right?) where left != right: left > right
            case (.some, nil): true
            case (nil, .some): false
            default: lhs.index < rhs.index
            }
        }
        .map(\.plan)
    }

    /// The average days since a plan's muscles were last trained, or `nil` when it has no known muscles.
    private func rest(of plan: WorkoutPlan, at date: Date) -> Double? {
        let set = muscles(of: plan)
        guard !set.isEmpty else { return nil }
        let days = set.map { muscle in
            lastTrained[muscle].map { max(0, date.timeIntervalSince($0) / 86_400) } ?? Self.neverTrainedDays
        }
        return days.reduce(0, +) / Double(days.count)
    }

    /// The muscles a plan trains.
    private func muscles(of plan: WorkoutPlan) -> Set<String> {
        Self.muscleSet(codes: plan.exercises.map(\.code), muscles: muscles)
    }

    /// The counted muscles of some exercise codes.
    private static func muscleSet(codes: [String], muscles: (String) -> [String]) -> Set<String> {
        Set(codes.flatMap { MuscleVolume.trained(muscles($0)) })
    }

    /// Whether two muscle sets share more than ``similarShare`` of the smaller set.
    ///
    /// Measuring against the smaller set means a short plan that only repeats part of a longer
    /// one still counts as similar. Empty sets are never similar.
    static func isSimilar(_ lhs: Set<String>, _ rhs: Set<String>) -> Bool {
        let smaller = min(lhs.count, rhs.count)
        guard smaller > 0 else { return false }
        return Double(lhs.intersection(rhs).count) / Double(smaller) > similarShare
    }
}
