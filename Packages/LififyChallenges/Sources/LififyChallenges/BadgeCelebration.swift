import Foundation
import Observation

/// The badges waiting to be shown in the app, one at a time, right after they were earned.
@MainActor
@Observable
public final class BadgeCelebration {
    /// The one queue the app shows.
    public static let shared = BadgeCelebration()

    /// The badges still to show, oldest first.
    public private(set) var queue: [any AchievementBadge] = []

    /// The badge on screen now.
    public var current: (any AchievementBadge)? { queue.first }

    public init() {}

    /// Adds newly earned badges to the end of the queue.
    public func announce(_ badges: [any AchievementBadge]) {
        queue.append(contentsOf: badges)
    }

    /// Closes the badge on screen and shows the next one.
    public func dismiss() {
        if !queue.isEmpty { queue.removeFirst() }
    }

    /// The badges a settle earned: walking badges recorded for the first time, and depot badges of
    /// depot steps reached just now. A month or year ladder reaching a step again earns no badge.
    ///
    /// - Parameters:
    ///   - reachedSteps: The ladder steps the settle reached.
    ///   - freshStepBadges: The walking badges stored for the first time.
    /// - Returns: The badges to show, depot first, each in ascending order.
    public static func earned(reachedSteps: [(MilestoneLadder, Int)], freshStepBadges: [StepBadge]) -> [any AchievementBadge] {
        let depot = reachedSteps
            .filter { $0.0.kind == .depotValue }
            .compactMap { DepotBadges.badge(cents: $0.1) }
            .sorted { $0.threshold < $1.threshold }
        return depot + freshStepBadges
    }
}
