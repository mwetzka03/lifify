import Foundation
import LififyCore

/// A depot badge: something that costs about as much as the depot is worth.
///
/// Prices are rough guide values, not list prices; the text says "about" for that reason.
public struct DepotBadge: AchievementBadge, Equatable {
    /// The depot value of the badge, in cents.
    public let threshold: Int
    let nameDE: String
    let nameEN: String
    let detailDE: String
    let detailEN: String
    public let symbol: String

    /// The stored key, such as "depot-1000000"; it never changes once a badge exists.
    public var id: String { "depot-\(threshold)" }
    /// The badge's name, such as "Porsche 911".
    public var name: String { L(nameDE, nameEN) }
    /// What the depot value compares to.
    public var detail: String { L(detailDE, detailEN) }
}

/// The depot badges and the depot ladder they name, in ascending order.
public enum DepotBadges {
    /// Every depot badge.
    public static let all: [DepotBadge] = [
        badge(10_000, "Gebrauchter Kleinwagen", "Used small car", "So viel kostet etwa ein gebrauchter Kleinwagen.", "About the price of a used small car.", "car.side.fill"),
        badge(20_000, "Neuer Kleinwagen", "New small car", "So viel kostet etwa ein neuer Kleinwagen.", "About the price of a new small car.", "car.fill"),
        badge(30_000, "Ein Jahr Weltreise", "A year around the world", "Reicht etwa für ein Jahr Weltreise.", "About enough for a year of travelling the world.", "airplane"),
        badge(40_000, "Kompaktwagen", "Compact car", "So viel kostet etwa ein gut ausgestatteter Kompaktwagen.", "About the price of a well-equipped compact car.", "car.rear.fill"),
        badge(50_000, "Ein Jahresgehalt", "A year's salary", "Etwa ein durchschnittliches Brutto-Jahresgehalt in Deutschland.", "About an average gross yearly salary in Germany.", "briefcase.fill"),
        badge(75_000, "Wohnmobil", "Motorhome", "So viel kostet etwa ein neues Wohnmobil.", "About the price of a new motorhome.", "bus.fill"),
        badge(100_000, "Porsche 911", "Porsche 911", "So viel kostet etwa ein gebrauchter Porsche 911.", "About the price of a used Porsche 911.", "flag.checkered"),
        badge(150_000, "Segelyacht", "Sailing yacht", "So viel kostet etwa eine gebrauchte Segelyacht.", "About the price of a used sailing yacht.", "sailboat.fill"),
        badge(200_000, "Zwei-Zimmer-Wohnung", "Two-room flat", "So viel kostet etwa eine Zwei-Zimmer-Wohnung in einer Kleinstadt.", "About the price of a two-room flat in a small town.", "building.2.fill"),
        badge(250_000, "Lamborghini Huracán", "Lamborghini Huracán", "So viel kostet etwa ein Lamborghini Huracán.", "About the price of a Lamborghini Huracán.", "bolt.car.fill"),
        badge(300_000, "Sportflugzeug", "Light aircraft", "So viel kostet etwa ein gebrauchtes einmotoriges Flugzeug.", "About the price of a used single-engine plane.", "airplane.circle.fill"),
        badge(400_000, "Einfamilienhaus", "Family house", "So viel kostet etwa ein Einfamilienhaus im Umland.", "About the price of a family house outside the city.", "house.fill"),
        badge(500_000, "Ferrari", "Ferrari", "So viel kostet etwa ein Ferrari SF90.", "About the price of a Ferrari SF90.", "steeringwheel"),
        badge(750_000, "Privatinsel", "Private island", "So viel kostet etwa eine kleine Privatinsel.", "About the price of a small private island.", "beach.umbrella.fill"),
        badge(1_000_000, "Millionär", "Millionaire", "Eine Million Euro im Depot.", "A million euros in the depot.", "crown.fill")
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

    private static func badge(_ euros: Int, _ de: String, _ en: String, _ detailDE: String, _ detailEN: String, _ symbol: String) -> DepotBadge {
        DepotBadge(threshold: euros * 100, nameDE: de, nameEN: en, detailDE: detailDE, detailEN: detailEN, symbol: symbol)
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
        kind == .depotValue ? L("Depotabzeichen", "Depot badge") : L("Laufabzeichen", "Walking badge")
    }
}
