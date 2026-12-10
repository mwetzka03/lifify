import Foundation
import LififyCore

/// One variant of a savings plan to forecast: its amount, cadence, and how long it runs.
public struct SavingsPlanVariant: Equatable {
    public var amountCents: Int
    public var cadence: Cadence
    /// The months the plan keeps buying, or `nil` for the whole horizon.
    public var runMonths: Int?

    /// Creates a variant.
    public init(amountCents: Int, cadence: Cadence, runMonths: Int? = nil) {
        self.amountCents = amountCents
        self.cadence = cadence
        self.runMonths = runMonths
    }
}

/// The forecast of one variant at the end of the horizon.
public struct SavingsPlanOutcome: Equatable, Sendable {
    /// The new money paid in until the horizon.
    public let investedCents: Int
    /// The position's value at the horizon, today's value included.
    public let valueCents: Int
}

/// Forecasts a savings plan as it is and as a test variant, side by side; nothing is stored.
///
/// Each execution buys amount ÷ today's price, so without a return the value grows only by
/// the money paid in, as in the depot forecast. With the return scenario, today's value and
/// each execution grow monthly compounded from their month to the horizon.
public enum SavingsPlanWhatIf {
    /// The horizons the screen offers, in years.
    public static let horizonYears = [1, 5, 10, 20, 30]

    /// The forecast of one variant.
    ///
    /// - Parameters:
    ///   - variant: Amount, cadence, and run time.
    ///   - startValueCents: The position's value today.
    ///   - annualReturn: The yearly return of the scenario, or `nil` for no price changes.
    ///   - horizonMonths: The months from today to the forecast day.
    /// - Returns: The money paid in and the value at the horizon.
    public static func outcome(_ variant: SavingsPlanVariant, startValueCents: Int, annualReturn: Double?, horizonMonths: Int) -> SavingsPlanOutcome {
        let horizon = max(horizonMonths, 0)
        let runMonths = min(variant.runMonths ?? horizon, horizon)
        let perYear = Double(variant.cadence.chargesPerYear)
        let executions = Int((Double(runMonths) * perYear / 12 + 0.000_001).rounded(.down))
        let rate = annualReturn ?? 0
        var value = Double(startValueCents) * growth(rate, months: Double(horizon))
        for index in stride(from: 1, through: executions, by: 1) {
            let month = Double(index) * 12 / perYear
            value += Double(variant.amountCents) * growth(rate, months: Double(horizon) - month)
        }
        return SavingsPlanOutcome(investedCents: executions * variant.amountCents, valueCents: Int(value.rounded()))
    }

    /// Monthly compounding of a yearly return over some months.
    static func growth(_ annual: Double, months: Double) -> Double {
        guard months > 0, annual > -1 else { return 1 }
        return pow(1 + annual, months / 12)
    }
}
