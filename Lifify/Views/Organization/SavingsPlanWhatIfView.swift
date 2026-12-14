import LififyCore
import LififyFinance
import SwiftData
import SwiftUI

/// Tests another amount or run time of a savings plan against the plan as it is.
///
/// Nothing is stored until "Apply amount"; a run time cannot be stored, because plans have no end.
struct SavingsPlanWhatIfView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var holdings: [PortfolioHolding]
    let plan: SavingsPlanRecord
    let onApply: (SavingsPlanRecord) -> Void
    @State private var amount: String
    @State private var years = 10
    @State private var limitsRun = false
    @State private var runYears = 5

    init(plan: SavingsPlanRecord, onApply: @escaping (SavingsPlanRecord) -> Void) {
        self.plan = plan
        self.onApply = onApply
        _amount = State(initialValue: String(format: "%.2f", Double(plan.amountCents) / 100))
    }

    var body: some View {
        NavigationStack {
            AppForm {
                testSection
                resultSection
            }
            .navigationTitle(Strings.Finance.whatIf)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.General.close) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.Finance.applyAmount, action: apply)
                        .disabled(testCents == nil || testCents == plan.amountCents)
                }
            }
        }
    }

    /// The test amount, the run time, and the horizon.
    private var testSection: some View {
        Section {
            LabeledContent(Strings.General.today, value: "\(Money.string(cents: plan.amountCents)) · \(plan.cadence.label)")
            TextField(Strings.Finance.testAmount, text: $amount).keyboardType(.decimalPad)
            Toggle(Strings.Finance.runForALimitedTime, isOn: $limitsRun)
            if limitsRun {
                Stepper(Strings.Finance.runsYears(runYears), value: $runYears, in: 1...40)
            }
            Picker(Strings.Finance.forecastIn, selection: $years) {
                ForEach(SavingsPlanWhatIf.horizonYears, id: \.self) { Text(Strings.Finance.y($0)).tag($0) }
            }
            .pickerStyle(.segmented)
        } header: {
            Text(plan.name)
        }
    }

    /// The real and the test forecast side by side.
    private var resultSection: some View {
        let real = outcome(SavingsPlanVariant(amountCents: plan.amountCents, cadence: plan.cadence))
        let test = outcome(SavingsPlanVariant(amountCents: testCents ?? plan.amountCents, cadence: plan.cadence, runMonths: limitsRun ? runYears * 12 : nil))
        return Section {
            Grid(alignment: .trailing, horizontalSpacing: 12, verticalSpacing: 6) {
                GridRow {
                    Text("").gridColumnAlignment(.leading)
                    Text(Strings.Finance.asIs).font(.caption.weight(.semibold))
                    Text(Strings.Finance.test).font(.caption.weight(.semibold)).appAccentForeground()
                }
                resultRow(Strings.Finance.paidIn, real.investedCents, test.investedCents)
                resultRow(Strings.Finance.value, real.valueCents, test.valueCents)
            }
            LabeledContent(Strings.Finance.difference2) {
                Text(Money.string(cents: test.valueCents - real.valueCents))
                    .foregroundStyle(test.valueCents >= real.valueCents ? Color.green : Color.red)
            }
        } header: {
            InfoHeader(Strings.Finance.inYears(years), info: annualReturn == nil
                ? Strings.Finance.withoutPriceChangesEachExecutionBuys
                : Strings.Finance.withTheReturnScenarioOfA(percent))
        }
    }

    /// One line of the comparison.
    private func resultRow(_ title: String, _ real: Int, _ test: Int) -> some View {
        GridRow {
            Text(title)
            Text(Money.string(cents: real)).monospacedDigit()
            Text(Money.string(cents: test)).monospacedDigit()
        }
    }

    /// The forecast of a variant from the position's value today.
    private func outcome(_ variant: SavingsPlanVariant) -> SavingsPlanOutcome {
        SavingsPlanWhatIf.outcome(variant, startValueCents: startValue, annualReturn: annualReturn, horizonMonths: years * 12)
    }

    /// The test amount in cents, or `nil` while the field is not a positive amount.
    private var testCents: Int? {
        Money.cents(from: amount).flatMap { $0 > 0 ? $0 : nil }
    }

    /// The position the plan buys.
    private var holding: PortfolioHolding? {
        holdings.first { $0.id == plan.holdingID } ?? holdings.first { $0.symbol.uppercased() == plan.isin.uppercased() }
    }

    /// The position's value today, or 0 before the first purchase.
    private var startValue: Int {
        holding.map { HoldingMaintenance.marketValue(of: $0, through: FinanceClock.now, holdings: holdings) } ?? 0
    }

    /// The scenario's yearly return for the position, when the scenario is on.
    private var annualReturn: Double? {
        holding.flatMap(ReturnScenario.annualReturn(for:))
    }

    /// The scenario's return as a percent text.
    private var percent: String {
        "\(((annualReturn ?? 0) * 100).formatted(.number.precision(.fractionLength(0...1)))) %"
    }

    /// Stores the test amount on the plan and closes.
    private func apply() {
        guard let cents = testCents else { return }
        var updated = plan
        updated.amountCents = cents
        onApply(updated)
        dismiss()
    }
}
