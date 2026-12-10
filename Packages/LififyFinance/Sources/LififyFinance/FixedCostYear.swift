import Foundation
import LififyCore

/// One fixed cost turned into a yearly amount.
public struct FixedCostYearLine: Identifiable, Equatable {
    public let id: UUID
    public let name: String
    public let cadence: Cadence
    /// The amount of one charge, always positive.
    public let chargeCents: Int
    /// The charge times the charges per year.
    public let yearlyCents: Int

    /// The yearly amount spread over twelve months, rounded to whole cents.
    public var monthlyCents: Int {
        Int((Double(yearlyCents) / 12).rounded())
    }
}

/// Turns the running fixed costs and subscriptions into yearly amounts, largest first.
///
/// Savings-plan costs are left out because they are saving, not spending. A cost counts while
/// it is active and its last charge is not in the past; one that ends within the year still
/// shows its full yearly rate, so the list reads as "what this cost is worth per year".
@MainActor
public enum FixedCostYear {
    /// The yearly lines of the running costs, largest first, then by name.
    ///
    /// - Parameters:
    ///   - costs: All fixed costs.
    ///   - now: The day that decides whether a cost has ended.
    /// - Returns: One line per running cost.
    public static func lines(costs: [FixedCost], now: Date = FinanceClock.now) -> [FixedCostYearLine] {
        costs
            .filter { isRunning($0, now: now) && !SavingsPlanFixedCosts.isSavingsCost($0) }
            .map(line)
            .sorted { ($0.yearlyCents, $1.name) > ($1.yearlyCents, $0.name) }
    }

    /// The sum of all yearly amounts.
    public static func total(_ lines: [FixedCostYearLine]) -> Int {
        lines.reduce(0) { $0 + $1.yearlyCents }
    }

    /// Whether a cost still charges.
    static func isRunning(_ cost: FixedCost, now: Date) -> Bool {
        guard cost.isActive else { return false }
        guard let end = cost.endChargeDate else { return true }
        return Calendar.current.startOfDay(for: end) >= Calendar.current.startOfDay(for: now)
    }

    /// The yearly line of one cost.
    private static func line(_ cost: FixedCost) -> FixedCostYearLine {
        let charge = abs(cost.amountCents)
        return FixedCostYearLine(
            id: cost.id,
            name: cost.name,
            cadence: cost.cadence,
            chargeCents: charge,
            yearlyCents: charge * cost.cadence.chargesPerYear
        )
    }
}
