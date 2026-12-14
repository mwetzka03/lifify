import Foundation
import LififyCore

/// A depot badge: something that costs about as much as the depot is worth.
///
/// Prices are rough guide values, not list prices; the text says "about" for that reason.
public struct DepotBadge: AchievementBadge, Equatable {
    /// The depot value of the badge, in cents.
    public let threshold: Int
    public let symbol: String

    /// The stored key, such as "depot-1000000"; it never changes once a badge exists.
    public var id: String { "depot-\(threshold)" }
    /// The badge's name, such as "Porsche 911".
    public var name: String { Localizer.text("Challenges", "badge.\(id).name") }
    /// What the depot value compares to.
    public var detail: String { Localizer.text("Challenges", "badge.\(id).detail") }
}

/// The depot badges and the depot ladder they name, in ascending order.
public enum DepotBadges {
    /// Every depot badge.
    public static let all: [DepotBadge] = [
        badge(10_000, "car.side.fill"),
        badge(20_000, "car.fill"),
        badge(30_000, "airplane"),
        badge(40_000, "car.rear.fill"),
        badge(50_000, "briefcase.fill"),
        badge(75_000, "bus.fill"),
        badge(100_000, "flag.checkered"),
        badge(150_000, "sailboat.fill"),
        badge(200_000, "building.2.fill"),
        badge(250_000, "bolt.car.fill"),
        badge(300_000, "airplane.circle.fill"),
        badge(400_000, "house.fill"),
        badge(500_000, "steeringwheel"),
        badge(750_000, "beach.umbrella.fill"),
        badge(1_000_000, "crown.fill")
    ]

    /// The depot ladder's steps in cents: one per badge.
    public static var thresholds: [Int] { all.map(\.threshold) }

    /// The badge of a depot step in cents, if the step has one.
    public static func badge(cents: Int) -> DepotBadge? {
        all.first { $0.threshold == cents }
    }

    /// The earned depot badges by id, with the day each step was reached; reached depot steps stay.
    @MainActor
    public static func earned() -> [String: Date] {
        guard let ladder = MilestoneStore.all().first(where: { $0.kind == .depotValue }) else { return [:] }
        var result: [String: Date] = [:]
        for (step, day) in MilestoneStore.reached(ladder) {
            if let badge = badge(cents: step) { result[badge.id] = day }
        }
        return result
    }

    /// The earned depot badge with the highest value.
    @MainActor
    public static func highest() -> DepotBadge? {
        let have = earned()
        return all.last { have[$0.id] != nil }
    }

    /// A badge at a depot value in euros; its name and detail are in Challenges.strings under its id.
    private static func badge(_ euros: Int, _ symbol: String) -> DepotBadge {
        DepotBadge(threshold: euros * 100, symbol: symbol)
    }
}

/// Finds the badge of any ladder step.
public enum MilestoneBadges {
    /// The badge a step of a ladder kind stands for, if any: walking badges for the step ladders,
    /// depot badges for the depot.
    public static func badge(kind: MilestoneKind, threshold: Int) -> (any AchievementBadge)? {
        if kind == .depotValue { return DepotBadges.badge(cents: threshold) }
        guard let scope = StepBadges.scope(of: kind) else { return nil }
        return StepBadges.badge(scope, steps: threshold)
    }

    /// The name of a kind's badges: "Walking badges" or "Depot badges".
    public static func familyTitle(of kind: MilestoneKind) -> String {
        kind == .depotValue ? Strings.Challenges.depotBadge : Strings.Challenges.walkingBadge
    }
}
