import Foundation
import LififyCore
import LififyFinance
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The what-if forecast of a savings plan.
    @Suite("Savings plan what-if")
    struct SavingsPlanWhatIfTests {
        @Test func withoutAReturnTheValueGrowsOnlyByTheMoneyPaidIn() {
            let plan = SavingsPlanVariant(amountCents: 10_000, cadence: .monthly)
            let real = SavingsPlanWhatIf.outcome(plan, startValueCents: 50_000, annualReturn: nil, horizonMonths: 12)
            #expect(real.investedCents == 120_000)
            #expect(real.valueCents == 170_000)
            let weekly = SavingsPlanWhatIf.outcome(SavingsPlanVariant(amountCents: 1_000, cadence: .weekly), startValueCents: 0, annualReturn: nil, horizonMonths: 12)
            #expect(weekly.investedCents == 52_000)
        }

        @Test func aLimitedRunStopsBuyingButTheHorizonStays() {
            let limited = SavingsPlanVariant(amountCents: 10_000, cadence: .monthly, runMonths: 6)
            let outcome = SavingsPlanWhatIf.outcome(limited, startValueCents: 0, annualReturn: 0.12, horizonMonths: 12)
            #expect(outcome.investedCents == 60_000)
            // Each of the six buys keeps growing until month 12.
            let expected = (1...6).reduce(0.0) { $0 + 10_000 * pow(1.12, Double(12 - $1) / 12) }
            #expect(outcome.valueCents == Int(expected.rounded()))
        }

        @Test func theReturnCompoundsTodaysValueOverTheHorizon() {
            let none = SavingsPlanVariant(amountCents: 10_000, cadence: .monthly, runMonths: 0)
            let outcome = SavingsPlanWhatIf.outcome(none, startValueCents: 100_000, annualReturn: 0.07, horizonMonths: 24)
            #expect(outcome.investedCents == 0)
            #expect(outcome.valueCents == Int((100_000 * 1.07 * 1.07).rounded()))
        }
    }
}
