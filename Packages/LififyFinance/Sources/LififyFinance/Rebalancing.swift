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

    /// The gap between today's and the wanted share, in basis points.
    public var deviationBasisPoints: Int { currentBasisPoints - targetBasisPoints }

    /// Whether the gap is large enough to act on.
    public var isOff: Bool { abs(deviationBasisPoints) >= Rebalancing.toleranceBasisPoints }
}

/// Compares the depot with a target split and says how far each position is off.
///
/// Targets are stored per ISIN in basis points, so a fund held on two accounts counts once.
/// Positions without a target count as a target of 0 %, so they show up as "sell" once a split
/// exists; with no target at all nothing is off.
@MainActor
public enum Rebalancing {
    /// A gap of five percentage points or more counts as off.
    public nonisolated static let toleranceBasisPoints = 500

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
    /// - Parameters:
    ///   - positions: ISIN, name, and today's value of each position; equal ISINs are added up.
    ///   - targets: The wanted shares by ISIN, in basis points.
    /// - Returns: One row per ISIN, largest value first, with share, gap, and trade amount.
    public nonisolated static func rows(positions: [(isin: String, name: String, valueCents: Int)], targets: [String: Int]) -> [RebalanceRow] {
        var values: [String: Int] = [:]
        var names: [String: String] = [:]
        for position in positions {
            values[position.isin, default: 0] += max(position.valueCents, 0)
            names[position.isin] = names[position.isin] ?? position.name
        }
        let total = values.values.reduce(0, +)
        return values.keys.map { isin in
            let value = values[isin] ?? 0
            let target = targets[isin] ?? 0
            let current = total > 0 ? Int((Double(value) * 10_000 / Double(total)).rounded()) : 0
            let wanted = Int((Double(total) * Double(target) / 10_000).rounded())
            return RebalanceRow(
                id: isin, name: names[isin] ?? isin, valueCents: value,
                currentBasisPoints: current, targetBasisPoints: target, tradeCents: wanted - value
            )
        }
        .sorted { $0.valueCents > $1.valueCents }
    }

    /// The rows of today's depot with the stored targets.
    public static func rows(holdings: [PortfolioHolding], now: Date = FinanceClock.now) -> [RebalanceRow] {
        let positions = holdings.map { holding in
            (isin: holding.symbol.isEmpty ? holding.id.uuidString : holding.symbol,
             name: holding.name,
             valueCents: HoldingMaintenance.marketValue(of: holding, through: now, holdings: holdings))
        }
        return rows(positions: positions, targets: targets())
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
        case .etf: L("ETFs und Fonds", "ETFs and funds")
        case .stock: L("Aktien und Sonstiges", "Stocks and other")
        case .crypto: L("Krypto", "Crypto")
        }
    }

    /// The class of a position: crypto by its ISIN, funds as the depot detects them, the rest stocks.
    @MainActor
    public static func of(_ holding: PortfolioHolding) -> AssetClass {
        if SecurityProfile.isCrypto(isin: holding.symbol) { return .crypto }
        return FundDetection.isFund(holding) ? .etf : .stock
    }
}

/// The keys of class and country targets in the rebalancing table. Position targets keep their
/// ISIN as key, so the stored meaning of existing rows does not change.
enum RebalanceKey {
    static let classPrefix = "class:"
    static let countryPrefix = "country:"

    /// Whether a key belongs to a class or country target.
    static func isGroupKey(_ key: String) -> Bool {
        key.hasPrefix(classPrefix) || key.hasPrefix(countryPrefix)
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
        let stored = RecordTable.map(StoredRebalanceTarget.self)
        let explicit = AssetClass.allCases.reduce(into: [AssetClass: Int]()) { result, kind in
            if let value = stored[RebalanceKey.classPrefix + kind.rawValue] { result[kind] = value }
        }
        guard explicit.isEmpty else { return explicit }
        return Rebalancing.targets().reduce(into: [AssetClass: Int]()) { result, entry in
            if let kind = classes[entry.key] { result[kind, default: 0] += entry.value }
        }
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
    /// - Parameters:
    ///   - basisPoints: The share of the class, where 10,000 is the whole class.
    ///   - row: The position.
    ///   - classTarget: The class's share of the depot.
    public static func setShareInClass(_ basisPoints: Int, row: RebalanceRow, classTarget: Int) {
        Rebalancing.setTarget(ClassSplit.depotShare(classShare: basisPoints, classTarget: classTarget), for: row.id)
    }

    /// Splits a class target by today's weights of its positions.
    public static func distributeByWeight(_ kind: AssetClass, rows: [RebalanceRow], classes: [String: AssetClass]) {
        let members = rows.filter { classes[$0.id] == kind }
        let target = classTargets(classes: classes)[kind] ?? 0
        let spread = ClassSplit.scale(current: [:], values: Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0.valueCents) }), to: target)
        for (isin, value) in spread { Rebalancing.setTarget(value, for: isin) }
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
