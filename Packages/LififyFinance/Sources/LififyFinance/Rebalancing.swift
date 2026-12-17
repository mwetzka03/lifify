import Foundation
import LififyCore
import SwiftData

/// One depot position as rebalancing sees it: today's value and its target share.
public struct RebalanceRow: Equatable, Identifiable, Sendable {
    /// The ISIN, which joins positions of the same fund across accounts.
    public let id: String
    public let name: String
    public let valueCents: Int
    /// Today's share of the depot, in basis points (10,000 = 100 %).
    public let currentBasisPoints: Int
    /// The wanted share, in basis points.
    public let targetBasisPoints: Int
    /// The money to buy (positive) or sell (negative) to reach the target.
    public let tradeCents: Int
    /// The largest gap that still counts as within range, in basis points.
    public var toleranceBasisPoints = Rebalancing.standardToleranceBasisPoints
    /// Whether this position is the anchor the other targets are measured from.
    public var isAnchor = false

    /// The gap between today's and the wanted share, in basis points.
    public var deviationBasisPoints: Int { currentBasisPoints - targetBasisPoints }

    /// Whether the gap is larger than the tolerance. The anchor is never traded.
    public var isOff: Bool { !isAnchor && abs(deviationBasisPoints) > toleranceBasisPoints }
}

/// Compares the depot with a target split and says how far each position is off.
///
/// Targets are stored per ISIN in basis points, so a fund held on two accounts counts once.
/// Positions without a target count as a target of 0 %, so they show up as "sell" once a split
/// exists; with no target at all nothing is off.
@MainActor
public enum Rebalancing {
    /// A gap of more than a quarter percentage point counts as off, unless the owner sets another.
    public nonisolated static let standardToleranceBasisPoints = 25

    /// The stored targets by ISIN, in basis points. Class and country targets share the table
    /// under their own key prefixes and are left out here.
    public static func targets() -> [String: Int] {
        RecordTable.map(StoredRebalanceTarget.self).filter { !RebalanceKey.isGroupKey($0.key) }
    }

    /// Stores a target; zero or less removes it.
    public static func setTarget(_ basisPoints: Int, for isin: String) {
        RecordTable.set(StoredRebalanceTarget.self, key: isin, value: basisPoints > 0 ? min(basisPoints, 10_000) : nil)
    }

    /// The sum of all targets, which should be 10,000 (100 %).
    public static func targetSum(_ targets: [String: Int]) -> Int {
        targets.values.reduce(0, +)
    }

    /// Builds the rows from position values and targets.
    ///
    /// Without an anchor the wanted values are target × today's depot. With an anchor its value
    /// stays as it is and fixes the depot the targets refer to: anchor value ÷ anchor target. The
    /// other positions are then bought or sold toward that depot, and the anchor gets no trade.
    ///
    /// - Parameters:
    ///   - positions: ISIN, name, and today's value of each position; equal ISINs are added up.
    ///   - targets: The wanted shares by ISIN, in basis points.
    ///   - tolerance: The largest gap that still counts as within range.
    ///   - anchor: The ISIN of the anchor position, if one is chosen.
    /// - Returns: One row per ISIN, largest value first, with share, gap, and trade amount.
    public nonisolated static func rows(
        positions: [(isin: String, name: String, valueCents: Int)], targets: [String: Int],
        tolerance: Int = standardToleranceBasisPoints, anchor: String? = nil
    ) -> [RebalanceRow] {
        var values: [String: Int] = [:]
        var names: [String: String] = [:]
        for position in positions {
            values[position.isin, default: 0] += max(position.valueCents, 0)
            names[position.isin] = names[position.isin] ?? position.name
        }
        let total = values.values.reduce(0, +)
        let base = targetDepot(total: total, values: values, targets: targets, anchor: anchor)
        return values.keys.map { isin in
            let value = values[isin] ?? 0
            let target = targets[isin] ?? 0
            let current = total > 0 ? Int((Double(value) * 10_000 / Double(total)).rounded()) : 0
            let wanted = Int((base * Double(target) / 10_000).rounded())
            let isAnchor = isin == anchor && base != Double(total)
            return RebalanceRow(
                id: isin, name: names[isin] ?? isin, valueCents: value,
                currentBasisPoints: current, targetBasisPoints: target, tradeCents: isAnchor ? 0 : wanted - value,
                toleranceBasisPoints: tolerance, isAnchor: isAnchor
            )
        }
        .sorted { $0.valueCents > $1.valueCents }
    }

    /// The depot value the targets refer to: today's total, or anchor value ÷ anchor target.
    nonisolated static func targetDepot(total: Int, values: [String: Int], targets: [String: Int], anchor: String?) -> Double {
        guard let anchor, let target = targets[anchor], target > 0, let value = values[anchor], value > 0 else {
            return Double(total)
        }
        return Double(value) * 10_000 / Double(target)
    }

    /// The rows of today's depot with the stored targets, tolerance, and anchor.
    public static func rows(holdings: [PortfolioHolding], now: Date = FinanceClock.now) -> [RebalanceRow] {
        let positions = holdings.map { holding in
            (isin: holding.symbol.isEmpty ? holding.id.uuidString : holding.symbol,
             name: holding.name,
             valueCents: HoldingMaintenance.marketValue(of: holding, through: now, holdings: holdings))
        }
        return rows(positions: positions, targets: targets(), tolerance: RebalanceOptions.toleranceBasisPoints,
                    anchor: RebalanceOptions.anchor)
    }

    /// Takes today's shares as the target split, as a starting point to adjust from.
    ///
    /// Rounding is evened out on the largest position, so the targets add up to exactly 100 %.
    public static func adoptCurrentSplit(_ rows: [RebalanceRow]) {
        let shares = currentSplit(rows)
        for row in rows { setTarget(shares[row.id] ?? 0, for: row.id) }
    }

    /// Today's shares by ISIN, adding up to exactly 10,000 basis points when the depot has value.
    public nonisolated static func currentSplit(_ rows: [RebalanceRow]) -> [String: Int] {
        var shares = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0.currentBasisPoints) })
        let sum = shares.values.reduce(0, +)
        if sum > 0, let largest = rows.max(by: { $0.valueCents < $1.valueCents }) {
            shares[largest.id, default: 0] += 10_000 - sum
        }
        return shares
    }

    /// The rows that are off target, or none while no target split exists.
    public static func offTarget(_ rows: [RebalanceRow]) -> [RebalanceRow] {
        guard rows.contains(where: { $0.targetBasisPoints > 0 }) else { return [] }
        return rows.filter(\.isOff)
    }
}

/// The kinds of positions the target split is set by first.
public enum AssetClass: String, CaseIterable, Identifiable, Sendable {
    case etf, stock, crypto

    public var id: String { rawValue }

    /// The label in the app's language.
    public var label: String {
        switch self {
        case .etf: Strings.Finance.etfsAndFunds
        case .stock: Strings.Finance.stocksAndOther
        case .crypto: Strings.Finance.crypto
        }
    }

    /// The class of a position: crypto by its ISIN, funds as the depot detects them, the rest stocks.
    @MainActor
    public static func of(_ holding: PortfolioHolding) -> AssetClass {
        if SecurityProfile.isCrypto(isin: holding.symbol) { return .crypto }
        return FundDetection.isFund(holding) ? .etf : .stock
    }
}

/// The keys of class and country targets and of the options in the rebalancing table. Position
/// targets keep their ISIN as key, so the stored meaning of existing rows does not change.
enum RebalanceKey {
    static let classPrefix = "class:"
    static let countryPrefix = "country:"
    static let optionPrefix = "option:"

    /// Whether a key belongs to a class or country target or an option rather than a position.
    static func isGroupKey(_ key: String) -> Bool {
        key.hasPrefix(classPrefix) || key.hasPrefix(countryPrefix) || key.hasPrefix(optionPrefix)
    }
}

/// Target splits by asset class and by country on top of the position targets.
///
/// A class target is the share of the depot the class should have; the positions of the class
/// split it among themselves. A position's stored target stays its share of the whole depot
/// (class target × share in the class), so the trades and savings modes work unchanged.
/// Country targets are only compared with today's split; a fund holds many countries, so they
/// cannot be turned into position targets.
@MainActor
public enum ClassRebalancing {
    /// The class targets in basis points. Without stored ones they follow from the position
    /// targets, so a split set before class targets existed keeps working.
    ///
    /// - Parameter classes: The class of each position by ISIN.
    public static func classTargets(classes: [String: AssetClass]) -> [AssetClass: Int] {
        let explicit = storedClassTargets()
        guard explicit.isEmpty else { return explicit }
        return Rebalancing.targets().reduce(into: [AssetClass: Int]()) { result, entry in
            if let kind = classes[entry.key] { result[kind, default: 0] += entry.value }
        }
    }

    /// The class targets stored under their own keys, without the ones that follow from positions.
    static func storedClassTargets() -> [AssetClass: Int] {
        let stored = RecordTable.map(StoredRebalanceTarget.self)
        return AssetClass.allCases.reduce(into: [AssetClass: Int]()) { result, kind in
            if let value = stored[RebalanceKey.classPrefix + kind.rawValue] { result[kind] = value }
        }
    }

    /// Stores today's class targets under their own keys while they only follow from the
    /// position targets, and returns them.
    ///
    /// A class target that follows from the positions would move with every position the owner
    /// edits, and a share within the class would then refer to a different whole after each save.
    /// Freezing keeps the whole fixed; the targets themselves do not change.
    ///
    /// - Parameter classes: The class of each position by ISIN.
    /// - Returns: The class targets in basis points, now all stored.
    @discardableResult
    public static func freezeClassTargets(classes: [String: AssetClass]) -> [AssetClass: Int] {
        let targets = classTargets(classes: classes)
        if storedClassTargets().isEmpty {
            for (kind, value) in targets { storeGroup(RebalanceKey.classPrefix + kind.rawValue, value) }
        }
        return targets
    }

    /// Sets a class target and spreads it over the class's positions.
    ///
    /// - Parameters:
    ///   - basisPoints: The class's wanted share of the depot.
    ///   - kind: The class.
    ///   - rows: Today's rows of all positions.
    ///   - classes: The class of each position by ISIN.
    public static func setClassTarget(_ basisPoints: Int, for kind: AssetClass, rows: [RebalanceRow], classes: [String: AssetClass]) {
        var all = classTargets(classes: classes)
        all[kind] = max(0, min(basisPoints, 10_000))
        for (key, value) in all { storeGroup(RebalanceKey.classPrefix + key.rawValue, value) }
        let members = rows.filter { classes[$0.id] == kind }
        let spread = ClassSplit.scale(
            current: Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0.targetBasisPoints) }),
            values: Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0.valueCents) }),
            to: all[kind] ?? 0
        )
        for (isin, value) in spread { Rebalancing.setTarget(value, for: isin) }
    }

    /// Sets a position's share within its class.
    ///
    /// The class target is read from storage at the moment of saving and frozen first (see
    /// ``freezeClassTargets(classes:)``), so saving the same share again gives the same target,
    /// and a value captured by a screen before an earlier save cannot leak in.
    ///
    /// - Parameters:
    ///   - basisPoints: The share of the class, where 10,000 is the whole class.
    ///   - row: The position.
    ///   - classes: The class of each position by ISIN.
    public static func setShareInClass(_ basisPoints: Int, row: RebalanceRow, classes: [String: AssetClass]) {
        guard let kind = classes[row.id] else { return }
        let classTarget = freezeClassTargets(classes: classes)[kind] ?? 0
        Rebalancing.setTarget(ClassSplit.depotShare(classShare: basisPoints, classTarget: classTarget), for: row.id)
    }

    /// Splits a class target by today's weights of its positions.
    public static func distributeByWeight(_ kind: AssetClass, rows: [RebalanceRow], classes: [String: AssetClass]) {
        let members = rows.filter { classes[$0.id] == kind }
        let target = classTargets(classes: classes)[kind] ?? 0
        let spread = ClassSplit.scale(current: [:], values: Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0.valueCents) }), to: target)
        for (isin, value) in spread { Rebalancing.setTarget(value, for: isin) }
    }

    /// Sets all position targets from the class and country targets (``CountryWeighting``).
    ///
    /// - Parameters:
    ///   - rows: Today's rows of all positions.
    ///   - classes: The class of each position by ISIN.
    ///   - exposure: The share of each position in each targeted country.
    public static func distributeByCountries(rows: [RebalanceRow], classes: [String: AssetClass], exposure: [String: [String: Double]]) {
        let targets = CountryWeighting.distribute(
            values: Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0.valueCents) }), classes: classes,
            classTargets: classTargets(classes: classes), exposure: exposure, countryTargets: countryTargets()
        )
        for row in rows { Rebalancing.setTarget(targets[row.id] ?? 0, for: row.id) }
    }

    /// The share of each position in each country code, from the ETF data and the ISINs.
    ///
    /// - Parameters:
    ///   - positions: The depot positions with their fund holdings.
    ///   - codes: The country codes to look up.
    /// - Returns: For each ISIN the share per code, where 1 is the whole position.
    public static func exposure(positions: [LookThroughPosition], codes: [String]) -> [String: [String: Double]] {
        positions.reduce(into: [String: [String: Double]]()) { result, position in
            for code in codes {
                let label = CountryNames.display(code: code) ?? code
                let share = DepotBreakdown.countryShare(label, in: position)
                // The same fund on two accounts has the same split, so it is set, not added.
                if share > 0 { result[position.isin, default: [:]][code] = share }
            }
        }
    }

    /// The country targets by ISO code, in basis points.
    public static func countryTargets() -> [String: Int] {
        RecordTable.map(StoredRebalanceTarget.self).reduce(into: [String: Int]()) { result, entry in
            guard entry.key.hasPrefix(RebalanceKey.countryPrefix) else { return }
            result[String(entry.key.dropFirst(RebalanceKey.countryPrefix.count))] = entry.value
        }
    }

    /// Stores a country target; zero removes it.
    public static func setCountryTarget(_ basisPoints: Int, code: String) {
        storeGroup(RebalanceKey.countryPrefix + code.uppercased(), basisPoints)
    }

    /// Stores or removes one class or country row.
    private static func storeGroup(_ key: String, _ value: Int) {
        RecordTable.set(StoredRebalanceTarget.self, key: key, value: value > 0 ? min(value, 10_000) : nil)
    }
}

/// The arithmetic of class targets, kept free of storage so it can be tested.
public enum ClassSplit {
    /// A share of a class as a share of the depot.
    public static func depotShare(classShare: Int, classTarget: Int) -> Int {
        Int((Double(classShare) * Double(classTarget) / 10_000).rounded())
    }

    /// A position's target as a share of its class, where 10,000 is the whole class.
    public static func classShare(depotShare: Int, classTarget: Int) -> Int {
        classTarget > 0 ? Int((Double(depotShare) * 10_000 / Double(classTarget)).rounded()) : 0
    }

    /// Spreads a class target over its positions: in the proportions of their current targets,
    /// or by today's values while they have none. Rounding goes to the largest part, so the
    /// parts add up to the class target exactly.
    ///
    /// - Parameters:
    ///   - current: The positions' targets today, by ISIN.
    ///   - values: The positions' values today, by ISIN.
    ///   - target: The class target in basis points.
    /// - Returns: The new target of every position in the class.
    public static func scale(current: [String: Int], values: [String: Int], to target: Int) -> [String: Int] {
        let weights = current.values.reduce(0, +) > 0 ? current : values
        let total = weights.values.reduce(0, +)
        guard total > 0 else { return values.mapValues { _ in 0 } }
        var result = weights.mapValues { Int((Double($0) * Double(target) / Double(total)).rounded()) }
        if let largest = weights.max(by: { $0.value < $1.value })?.key {
            result[largest, default: 0] += target - result.values.reduce(0, +)
        }
        for key in values.keys where result[key] == nil { result[key] = 0 }
        return result
    }
}
