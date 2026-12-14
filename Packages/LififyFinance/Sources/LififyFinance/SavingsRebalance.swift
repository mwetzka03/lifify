import Foundation

/// One position's weekly savings rate while the depot catches up with its targets.
public struct SavingsRebalanceLine: Identifiable, Equatable, Sendable {
    /// The ISIN, as in ``RebalanceRow``.
    public let id: String
    public let name: String
    /// What the active savings plans put into the position per week today.
    public let currentWeeklyCents: Int
    /// The suggested weekly rate until the targets are reached.
    public let catchUpWeeklyCents: Int
    /// The weekly rate after that, which keeps the target split.
    public let keepWeeklyCents: Int
    /// Whether this is the anchor, whose rate the owner sets.
    public var isAnchor = false
}

/// How the weekly savings money is split so underweight positions catch up without selling.
public struct SavingsRebalancePlan: Equatable, Sendable {
    public var lines: [SavingsRebalanceLine] = []
    /// The weeks until every saved position is at its target, or `nil` without money or when it
    /// takes longer than ten years.
    public var weeks: Int?
    /// The money the savings plans may invest per week, the anchor's rate included.
    public var weeklyCents = 0
    /// Positions with value but no target: only a sale brings them down, so they get no money.
    public var sellOnly: [String] = []
    /// Positions with a target that are left out of the savings, such as stocks while only ETFs
    /// are saved.
    public var notSaved: [String] = []

    /// The months until the targets, at four executions a month as Trade Republic runs them.
    public var months: Int? { weeks.map { Int((Double($0) / Double(SavingsRebalance.weeksPerMonth)).rounded(.up)) } }
}

/// What the savings plan is built from.
public struct SavingsRebalanceInput: Sendable {
    public var rows: [RebalanceRow]
    /// The most the owner saves per week, the anchor's rate included.
    public var weeklyCents: Int
    /// Today's weekly rate per ISIN from the active plans.
    public var currentRates: [String: Int] = [:]
    /// The ISINs that may receive money; the others keep their value.
    public var eligible: Set<String>
    /// The anchor's ISIN, whose rate is fixed and whose value sets the target depot.
    public var anchor: String?
    /// The anchor's weekly rate.
    public var anchorWeeklyCents = 0

    /// Creates the input.
    public init(rows: [RebalanceRow], weeklyCents: Int, currentRates: [String: Int] = [:], eligible: Set<String>,
                anchor: String? = nil, anchorWeeklyCents: Int = 0) {
        self.rows = rows
        self.weeklyCents = weeklyCents
        self.currentRates = currentRates
        self.eligible = eligible
        self.anchor = anchor
        self.anchorWeeklyCents = anchorWeeklyCents
    }
}

/// Rebalancing through the weekly savings rates instead of selling.
///
/// The positions with a target make up the reference depot. After `k` weeks it is worth
/// `V + k × W` (or, with an anchor, anchor value after `k` weeks ÷ anchor target). Position `i`
/// should then hold `target_i × depot`. The smallest `k` at which the missing money of all saved
/// positions fits into `k` weeks of savings sets the catch-up; until then each saved position
/// receives its share of what is missing. Positions above their target get nothing and are
/// diluted. Afterwards the money follows the target split.
public enum SavingsRebalance {
    /// Trade Republic runs a weekly plan four times a month.
    public static let weeksPerMonth = 4
    /// Ten years; a catch-up that takes longer counts as out of reach.
    static let maxWeeks = 520

    /// Builds the plan.
    ///
    /// - Parameter input: The rows, the weekly money, the saved positions, and the anchor.
    /// - Returns: The rates during and after the catch-up, and the weeks it takes.
    public static func plan(_ input: SavingsRebalanceInput) -> SavingsRebalancePlan {
        var plan = SavingsRebalancePlan(weeklyCents: input.weeklyCents)
        plan.sellOnly = input.rows.filter { $0.targetBasisPoints <= 0 && $0.valueCents > 0 }.map(\.name)
        let anchor = anchorRow(input)
        let saved = input.rows.filter { $0.targetBasisPoints > 0 && input.eligible.contains($0.id) && $0.id != anchor?.id }
        plan.notSaved = input.rows.filter { $0.targetBasisPoints > 0 && !input.eligible.contains($0.id) && $0.id != anchor?.id }.map(\.name)
        let anchorRate = anchor == nil ? 0 : min(max(input.anchorWeeklyCents, 0), input.weeklyCents)
        let budget = input.weeklyCents - anchorRate
        guard budget > 0, !saved.isEmpty else {
            plan.lines = anchorLine(anchor, rate: anchorRate, input: input)
            return plan
        }
        let depot = { (week: Int) in depotValue(after: week, input: input, anchor: anchor, anchorRate: anchorRate) }
        let missing = { (week: Int) in saved.map { max(0, Double($0.targetBasisPoints) * depot(week) / 10_000 - Double($0.valueCents)) } }
        let weeks = (0...maxWeeks).first { week in missing(week).reduce(0, +) <= Double(week * budget) + 0.5 }
        plan.weeks = weeks
        let horizon = weeks ?? maxWeeks
        let needed = horizon == 0 ? saved.map { Double($0.targetBasisPoints) } : missing(horizon)
        let catchUp = distribute(needed.reduce(0, +) > 0 ? needed : saved.map { Double($0.targetBasisPoints) }, total: budget)
        let keep = distribute(saved.map { Double($0.targetBasisPoints) }, total: budget)
        plan.lines = anchorLine(anchor, rate: anchorRate, input: input) + saved.indices.map { index in
            SavingsRebalanceLine(id: saved[index].id, name: saved[index].name, currentWeeklyCents: input.currentRates[saved[index].id] ?? 0,
                                 catchUpWeeklyCents: catchUp[index], keepWeeklyCents: keep[index])
        }
        return plan
    }

    /// The anchor row, when one is chosen and it has a target and a value.
    static func anchorRow(_ input: SavingsRebalanceInput) -> RebalanceRow? {
        guard let anchor = input.anchor else { return nil }
        return input.rows.first { $0.id == anchor && $0.targetBasisPoints > 0 && $0.valueCents > 0 }
    }

    /// The value of the reference depot after some weeks of saving.
    static func depotValue(after weeks: Int, input: SavingsRebalanceInput, anchor: RebalanceRow?, anchorRate: Int) -> Double {
        if let anchor {
            return Double(anchor.valueCents + weeks * anchorRate) * 10_000 / Double(anchor.targetBasisPoints)
        }
        let targeted = input.rows.filter { $0.targetBasisPoints > 0 }
        let value = Double(targeted.reduce(0) { $0 + $1.valueCents } + weeks * input.weeklyCents)
        let share = Double(targeted.reduce(0) { $0 + $1.targetBasisPoints })
        return share > 0 ? value * 10_000 / share : 0
    }

    /// The anchor's own line, whose rate stays as the owner set it.
    static func anchorLine(_ anchor: RebalanceRow?, rate: Int, input: SavingsRebalanceInput) -> [SavingsRebalanceLine] {
        guard let anchor else { return [] }
        return [SavingsRebalanceLine(id: anchor.id, name: anchor.name, currentWeeklyCents: input.currentRates[anchor.id] ?? 0,
                                     catchUpWeeklyCents: rate, keepWeeklyCents: rate, isAnchor: true)]
    }

    /// Today's weekly plan money per ISIN: the monthly cost spread over four executions.
    public static func currentRates(_ plans: [SavingsPlanRecord]) -> [String: Int] {
        plans.filter(\.active).reduce(into: [:]) { $0[$1.isin, default: 0] += $1.monthlyCostCents }
            .mapValues { Int((Double($0) / Double(weeksPerMonth)).rounded()) }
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
