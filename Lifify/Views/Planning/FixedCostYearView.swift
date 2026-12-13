import LififyCore
import LififyFinance
import SwiftData
import SwiftUI

/// All running fixed costs and subscriptions as yearly amounts, largest first, with the total.
struct FixedCostYearView: View {
    @Query private var costs: [FixedCost]

    private var lines: [FixedCostYearLine] {
        FixedCostYear.lines(costs: costs)
    }

    var body: some View {
        let lines = lines
        List {
            Section {
                totalRow(FixedCostYear.total(lines))
            }
            .appGlassRow()
            Section {
                ForEach(lines) { line in
                    lineRow(line)
                }
            } header: {
                InfoHeader(L("Summe pro Jahr", "Total per year"), info: L(
                    "Hochgerechnet aus Betrag und Rhythmus. Sparpläne und beendete Fixkosten zählen nicht mit.",
                    "Projected from amount and cadence. Savings plans and ended fixed costs are left out."
                ))
            }
            .appGlassRow()
        }
        .overlay {
            if lines.isEmpty {
                ContentUnavailableView(L("Keine Fixkosten", "No fixed costs"), systemImage: "repeat")
            }
        }
        .appGlassList()
        .navigationTitle(L("Fixkosten pro Jahr", "Fixed costs per year"))
    }

    /// The yearly total with its monthly share.
    private func totalRow(_ total: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L("Summe pro Jahr", "Total per year"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(Money.string(cents: -total))
                .font(.title2.weight(.semibold))
                .foregroundStyle(.red)
                .monospacedDigit()
            Text("\(L("Im Monat", "Per month")) \(Money.string(cents: -Int((Double(total) / 12).rounded())))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// One cost with its charge and yearly amount.
    private func lineRow(_ line: FixedCostYearLine) -> some View {
        HStack {
            AppSymbolImage(name: IconPreferenceStore.icon(for: line.id, fallback: "repeat"))
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(line.name)
                Text("\(Money.string(cents: -line.chargeCents)) · \(line.cadence.label)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(Money.string(cents: -line.yearlyCents))
                .foregroundStyle(.red)
                .monospacedDigit()
        }
    }
}
