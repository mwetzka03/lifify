import Foundation

/// One position's savings rate while the depot catches up with its targets.
public struct SavingsRebalanceLine: Identifiable, Equatable, Sendable {
    /// The ISIN, as in ``RebalanceRow``.
    public let id: String
    public let name: String
    /// What the active savings plans put into the position per month today.
    public let currentMonthlyCents: Int
    /// The suggested monthly rate until the targets are reached.
    public let catchUpMonthlyCents: Int
    /// The monthly rate after that, which keeps the target split.
    public let keepMonthlyCents: Int
}

/// How the monthly savings money is split so underweight positions catch up without selling.
public struct SavingsRebalancePlan: Equatable, Sendable {
    public var lines: [SavingsRebalanceLine] = []
    /// The months until every position with a target is at or above it, or `nil` without plan money.
    public var months: Int?
    /// The money the savings plans invest per month.
    public var monthlyCents = 0
    /// Positions with value but no target: only a sale brings them down, so they get no money.
    public var sellOnly: [String] = []
}

/// Rebalancing through the savings rates instead of selling.
///
/// The idea: positions above their target get no new money until the depot has grown around
/// them. After `k` months of saving `M`, position `i` is at its target when
/// `value_i = target_i × (V + k × M)`. The overweight position that needs the longest sets `k`;
/// until then each position receives exactly what lifts it to its target by that month, which
/// adds up to `M` per month. Afterwards the money follows the target split.
public enum SavingsRebalance {
    /// Builds the plan for the rows of the depot.
    ///
    /// - Parameters:
    ///   - rows: The rebalancing rows with today's values and targets.
    ///   - monthlyCents: The plan money per month.
    ///   - currentRates: Today's monthly rate per ISIN from the active plans.
    /// - Returns: The rates during and after the catch-up, and the months it takes.
    public static func plan(rows: [RebalanceRow], monthlyCents: Int, currentRates: [String: Int]) -> SavingsRebalancePlan {
        let eligible = rows.filter { $0.targetBasisPoints > 0 }
        var plan = SavingsRebalancePlan(monthlyCents: monthlyCents)
        plan.sellOnly = rows.filter { $0.targetBasisPoints <= 0 && $0.valueCents > 0 }.map(\.name)
        let targetSum = Double(eligible.reduce(0) { $0 + $1.targetBasisPoints })
        guard monthlyCents > 0, targetSum > 0 else { return plan }
        let shares = eligible.map { Double($0.targetBasisPoints) / targetSum }
        let values = eligible.map { Double($0.valueCents) }
        let months = catchUpMonths(values: values, shares: shares, monthly: Double(monthlyCents))
        let horizon = Double(max(months, 1))
        let total = values.reduce(0, +) + horizon * Double(monthlyCents)
        let needed = zip(values, shares).map { max(0, $1 * total - $0) / horizon }
        let catchUp = distribute(needed, total: monthlyCents)
        let keep = distribute(shares.map { $0 * Double(monthlyCents) }, total: monthlyCents)
        plan.months = months
        plan.lines = eligible.indices.map { index in
            let row = eligible[index]
            return SavingsRebalanceLine(
                id: row.id, name: row.name, currentMonthlyCents: currentRates[row.id] ?? 0,
                catchUpMonthlyCents: catchUp[index], keepMonthlyCents: keep[index]
            )
        }
        return plan
    }

    /// Today's monthly plan money per ISIN.
    public static func currentRates(_ plans: [SavingsPlanRecord]) -> [String: Int] {
        plans.filter(\.active).reduce(into: [:]) { $0[$1.isin, default: 0] += $1.monthlyCostCents }
    }

    /// The whole months until no position is above its target, at least 0.
    static func catchUpMonths(values: [Double], shares: [Double], monthly: Double) -> Int {
        let total = values.reduce(0, +)
        let longest = zip(values, shares).map { ($0 / $1 - total) / monthly }.max() ?? 0
        // A tiny tolerance keeps rounding noise from adding a month.
        return max(0, Int((longest - 0.000_001).rounded(.up)))
    }

    /// Rounds amounts to whole cents that add up to the total, by the largest remainders.
    static func distribute(_ amounts: [Double], total: Int) -> [Int] {
        let sum = amounts.reduce(0, +)
        guard sum > 0 else { return amounts.map { _ in 0 } }
        let scaled = amounts.map { $0 / sum * Double(total) }
        var cents = scaled.map { Int($0.rounded(.down)) }
        let order = scaled.indices.sorted { scaled[$0] - Double(cents[$0]) > scaled[$1] - Double(cents[$1]) }
        for index in order.prefix(total - cents.reduce(0, +)) { cents[index] += 1 }
        return cents
    }
}
