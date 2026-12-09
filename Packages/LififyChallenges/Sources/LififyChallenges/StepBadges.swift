import Foundation
import LififyCore

/// Which step ladder a badge belongs to: the running month, the running year, or all steps.
public enum StepBadgeScope: String, CaseIterable, Identifiable, Sendable {
    case month
    case year
    case total

    public var id: String { rawValue }

    /// The heading of the scope, such as "In a month".
    public var title: String {
        switch self {
        case .month: L("Im Monat", "In a month")
        case .year: L("Im Jahr", "In a year")
        case .total: L("Gesamt", "In total")
        }
    }

    /// The milestone ladder whose steps the badges name.
    public var ladderKind: MilestoneKind {
        switch self {
        case .month: .stepsMonth
        case .year: .stepsYear
        case .total: .steps
        }
    }
}

/// What every badge shows: a name, what it compares to, a symbol, and the ladder step it stands for.
public protocol AchievementBadge: Identifiable, Sendable where ID == String {
    /// The badge's name, such as "Manhattan" or "Porsche 911".
    var name: String { get }
    /// What the step compares to.
    var detail: String { get }
    /// The SF Symbol drawn on the badge.
    var symbol: String { get }
    /// The ladder step: steps for a walking badge, cents for a depot badge.
    var threshold: Int { get }
}

/// A walking badge: a place or a route about as long as the steps it stands for.
///
/// Distances assume about 0.75 m per step; the text names the walked distance and what it
/// compares to, so the comparison stays honest where it is only close.
public struct StepBadge: AchievementBadge, Equatable {
    public let scope: StepBadgeScope
    public let steps: Int
    let nameDE: String
    let nameEN: String
    let detailDE: String
    let detailEN: String
    public let symbol: String

    /// The stored key, such as "month-30000"; it never changes once a badge exists.
    public var id: String { "\(scope.rawValue)-\(steps)" }
    /// The badge's name, such as "Manhattan".
    public var name: String { L(nameDE, nameEN) }
    /// What the walked distance compares to.
    public var detail: String { L(detailDE, detailEN) }
    /// The steps of the badge.
    public var threshold: Int { steps }
    /// The distance of the steps in whole kilometres.
    public var kilometres: Int { Int((Double(steps) * StepBadges.metresPerStep / 1_000).rounded()) }
}

/// All walking badges, by scope and in ascending order.
public enum StepBadges {
    /// The length of one step used for the distances.
    public static let metresPerStep = 0.75

    /// Every badge: month, then year, then total.
    public static let all: [StepBadge] = month + year + total

    /// The badges of one scope, in ascending order.
    public static func badges(_ scope: StepBadgeScope) -> [StepBadge] {
        all.filter { $0.scope == scope }
    }

    /// The steps of a scope's ladder.
    public static func thresholds(_ scope: StepBadgeScope) -> [Int] {
        badges(scope).map(\.steps)
    }

    /// The badge of a ladder step, if the step has one.
    public static func badge(_ scope: StepBadgeScope, steps: Int) -> StepBadge? {
        badges(scope).first { $0.steps == steps }
    }

    /// The scope a milestone kind belongs to, or `nil` for other kinds.
    public static func scope(of kind: MilestoneKind) -> StepBadgeScope? {
        StepBadgeScope.allCases.first { $0.ladderKind == kind }
    }

    private static func badge(_ scope: StepBadgeScope, _ steps: Int, _ de: String, _ en: String, _ detailDE: String, _ detailEN: String, _ symbol: String) -> StepBadge {
        StepBadge(scope: scope, steps: steps, nameDE: de, nameEN: en, detailDE: detailDE, detailEN: detailEN, symbol: symbol)
    }

    static let month: [StepBadge] = [
        badge(.month, 30_000, "Manhattan", "Manhattan", "Einmal Manhattan der Länge nach (≈ 21,6 km).", "Manhattan end to end (≈ 21.6 km).", "building.2.fill"),
        badge(.month, 60_000, "Marathon", "Marathon", "Mehr als ein Marathon (42,2 km).", "More than a marathon (42.2 km).", "figure.run"),
        badge(.month, 150_000, "Mallorca", "Mallorca", "Einmal quer über Mallorca (≈ 100 km).", "Across Mallorca (≈ 100 km).", "sun.max.fill"),
        badge(.month, 200_000, "Berliner Mauerweg", "Berlin Wall Trail", "Fast der ganze Berliner Mauerweg (≈ 160 km).", "Nearly the whole Berlin Wall Trail (≈ 160 km).", "building.columns.fill"),
        badge(.month, 250_000, "Tour du Mont Blanc", "Tour du Mont Blanc", "Einmal um den Mont Blanc (≈ 170 km).", "Around Mont Blanc (≈ 170 km).", "mountain.2.fill"),
        badge(.month, 300_000, "Kreta", "Crete", "Fast Kreta der Länge nach (≈ 260 km).", "Nearly Crete end to end (≈ 260 km).", "sailboat.fill"),
        badge(.month, 400_000, "Sizilien", "Sicily", "Einmal quer durch Sizilien (≈ 280 km).", "Across Sicily (≈ 280 km).", "flame.fill"),
        badge(.month, 500_000, "Schottland", "Scotland", "Fast Schottland von Süd nach Nord (≈ 440 km).", "Nearly Scotland south to north (≈ 440 km).", "tree.fill")
    ]

    static let year: [StepBadge] = [
        badge(.year, 500_000, "Grand Canyon", "Grand Canyon", "Fast der ganze Grand Canyon (≈ 446 km).", "Nearly the whole Grand Canyon (≈ 446 km).", "sun.horizon.fill"),
        badge(.year, 1_000_000, "Jakobsweg", "Camino de Santiago", "Fast der ganze Camino Francés (≈ 780 km).", "Nearly the whole Camino Francés (≈ 780 km).", "figure.hiking"),
        badge(.year, 1_500_000, "Alpenbogen", "Alpine arc", "Fast der ganze Bogen der Alpen (≈ 1.200 km).", "Nearly the whole arc of the Alps (≈ 1,200 km).", "snowflake"),
        badge(.year, 2_000_000, "Island-Ringstraße", "Iceland's Ring Road", "Mehr als einmal rund um Island (≈ 1.320 km).", "More than once around Iceland (≈ 1,320 km).", "globe.europe.africa.fill"),
        badge(.year, 2_500_000, "Norwegen", "Norway", "Norwegen der Länge nach (≈ 1.750 km).", "Norway end to end (≈ 1,750 km).", "water.waves"),
        badge(.year, 3_000_000, "Great Barrier Reef", "Great Barrier Reef", "Fast das ganze Great Barrier Reef (≈ 2.300 km).", "Nearly the whole Great Barrier Reef (≈ 2,300 km).", "fish.fill"),
        badge(.year, 4_000_000, "Donau", "Danube", "Die Donau von der Quelle bis zum Schwarzen Meer (≈ 2.850 km).", "The Danube from its source to the Black Sea (≈ 2,850 km).", "drop.fill"),
        badge(.year, 5_000_000, "Route 66", "Route 66", "Fast die ganze Route 66 (≈ 3.940 km).", "Nearly all of Route 66 (≈ 3,940 km).", "road.lanes")
    ]

    static let total: [StepBadge] = [
        badge(.total, 5_000_000, "USA von Küste zu Küste", "USA coast to coast", "Ein großes Stück quer durch die USA (≈ 4.500 km).", "A long way across the USA (≈ 4,500 km).", "flag.fill"),
        badge(.total, 7_500_000, "Mekong", "Mekong", "Weiter, als der Mekong lang ist (≈ 4.900 km).", "Farther than the Mekong is long (≈ 4,900 km).", "water.waves"),
        badge(.total, 10_000_000, "Amazonas", "Amazon", "Weiter, als der Amazonas lang ist (≈ 6.400 km).", "Farther than the Amazon is long (≈ 6,400 km).", "leaf.fill"),
        badge(.total, 12_500_000, "Chinesische Mauer", "Great Wall of China", "Weiter als die Ming-Mauer (≈ 8.850 km).", "Farther than the Ming wall (≈ 8,850 km).", "building.columns.fill"),
        badge(.total, 15_000_000, "Anden", "Andes", "Weiter als die Anden, die längste Gebirgskette der Welt (≈ 7.000 km).", "Farther than the Andes, the world's longest range (≈ 7,000 km).", "mountain.2.fill"),
        badge(.total, 20_000_000, "Australiens Highway 1", "Australia's Highway 1", "Einmal rund um Australien (≈ 14.500 km).", "Once around Australia (≈ 14,500 km).", "car.fill"),
        badge(.total, 25_000_000, "Nordpol – Südpol", "North Pole to South Pole", "Fast vom Nordpol zum Südpol (≈ 20.000 km).", "Nearly from pole to pole (≈ 20,000 km).", "location.north.fill"),
        badge(.total, 53_400_000, "Einmal um die Erde", "Around the Earth", "Einmal um den Äquator (≈ 40.075 km).", "Once around the equator (≈ 40,075 km).", "globe.americas.fill"),
        badge(.total, 512_000_000, "Bis zum Mond", "To the Moon", "Bis zum Mond (≈ 384.400 km).", "All the way to the Moon (≈ 384,400 km).", "moon.stars.fill")
    ]
}

/// The badges earned so far. A badge stays once earned, also after the month or year it was
/// walked in starts again; the first day it was reached is kept.
@MainActor
public enum StepBadgeStore {
    /// The earned badges by id, with the day each was first reached.
    public static func earned() -> [String: Date] {
        LinkTable.map(.stepBadges).compactMapValues { Double($0).map(Date.init(timeIntervalSince1970:)) }
    }

    /// Marks every badge the values reach and that is not earned yet.
    ///
    /// - Parameters:
    ///   - values: Today's steps of the month, the year, and in total.
    ///   - now: The day stored for new badges.
    /// - Returns: The badges earned just now, in ascending order.
    @discardableResult
    public static func record(values: MilestoneValues, now: Date = AppClock.now) -> [StepBadge] {
        let have = earned()
        let fresh = StepBadges.all.filter { badge in
            have[badge.id] == nil && badge.steps <= steps(of: badge.scope, in: values)
        }
        for badge in fresh {
            LinkTable.set(.stepBadges, key: badge.id, value: String(now.timeIntervalSince1970))
        }
        return fresh
    }

    /// The earned badge with the longest distance, the one shown on Health and in the profile.
    public static func highest() -> StepBadge? {
        let have = earned()
        return StepBadges.all.filter { have[$0.id] != nil }.max { lhs, rhs in
            lhs.steps == rhs.steps ? lhs.scope.order < rhs.scope.order : lhs.steps < rhs.steps
        }
    }

    /// The steps a scope counts.
    private static func steps(of scope: StepBadgeScope, in values: MilestoneValues) -> Int {
        switch scope {
        case .month: values.monthSteps
        case .year: values.yearSteps
        case .total: values.steps
        }
    }
}

extension StepBadgeScope {
    /// Total ranks above year and year above month when two badges have the same steps.
    var order: Int { StepBadgeScope.allCases.firstIndex(of: self) ?? 0 }
}
