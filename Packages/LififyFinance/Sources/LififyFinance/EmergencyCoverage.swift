import Foundation
import LififyCore

/// How many months of fixed and variable costs the emergency fund covers, with a traffic light.
///
/// The monthly costs are the plan, not the past: the running fixed costs per year ÷ 12 plus
/// the monthly variable budgets. Budget pools are left out, because they share the variable
/// budgets' money and would count it twice.
@MainActor
public enum EmergencyCoverage {
    /// The traffic light of a coverage.
    public enum Light: String, Sendable {
        case red, yellow, green
    }

    /// The months from which the light turns yellow.
    public nonisolated static let yellowKey = "lifify.emergencyFund.yellowMonths"
    /// The months above which the light turns green.
    public nonisolated static let greenKey = "lifify.emergencyFund.greenMonths"
    public nonisolated static let standardYellow = 3
    public nonisolated static let standardGreen = 6

    /// The planned costs of one month in cents.
    ///
    /// - Parameters:
    ///   - costs: All fixed costs; savings plans and ended costs do not count.
    ///   - budgets: The variable budgets with their monthly amounts.
    ///   - now: The day that decides whether a fixed cost has ended.
    /// - Returns: Fixed and variable costs of a month, positive.
    public static func monthlyCosts(costs: [FixedCost], budgets: [VariableBudget], now: Date = FinanceClock.now) -> Int {
        let fixed = Int((Double(FixedCostYear.total(FixedCostYear.lines(costs: costs, now: now))) / 12).rounded())
        return fixed + budgets.reduce(0) { $0 + abs($1.monthlyAmountCents) }
    }

    /// The months the fund covers, or `nil` without planned costs.
    public nonisolated static func months(fundCents: Int, monthlyCostCents: Int) -> Double? {
        guard monthlyCostCents > 0 else { return nil }
        return Double(max(fundCents, 0)) / Double(monthlyCostCents)
    }

    /// The light of a coverage: red under the yellow mark, yellow up to the green mark, green above.
    public nonisolated static func light(months: Double, yellow: Int, green: Int) -> Light {
        if months < Double(yellow) { return .red }
        return months > Double(green) ? .green : .yellow
    }

    /// The marks set in the settings, kept in order.
    public static func thresholds(defaults: UserDefaults = AppDefaults.store) -> (yellow: Int, green: Int) {
        let yellow = (defaults.object(forKey: yellowKey) as? Int) ?? standardYellow
        let green = (defaults.object(forKey: greenKey) as? Int) ?? standardGreen
        return (yellow, max(green, yellow))
    }
}
