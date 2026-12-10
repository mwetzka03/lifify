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

    /// The stored targets by ISIN, in basis points.
    public static func targets() -> [String: Int] {
        LinkTable.map(.rebalanceTarget).compactMapValues { Int($0) }
    }

    /// Stores a target; zero or less removes it.
    public static func setTarget(_ basisPoints: Int, for isin: String) {
        LinkTable.set(.rebalanceTarget, key: isin, value: basisPoints > 0 ? String(min(basisPoints, 10_000)) : nil)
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
