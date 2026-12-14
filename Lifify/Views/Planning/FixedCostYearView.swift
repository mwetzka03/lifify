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
                InfoHeader(Strings.Finance.totalPerYear, info: Strings.Finance.projectedFromAmountAndCadenceSavings)
            }
            .appGlassRow()
        }
        .overlay {
            if lines.isEmpty {
                ContentUnavailableView(Strings.Finance.noFixedCosts, systemImage: "repeat")
            }
        }
        .appGlassList()
        .navigationTitle(Strings.Finance.fixedCostsPerYear)
    }

    /// The yearly total with its monthly share.
    private func totalRow(_ total: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Strings.Finance.totalPerYear)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(Money.string(cents: -total))
                .font(.title2.weight(.semibold))
                .foregroundStyle(.red)
                .monospacedDigit()
            Text("\(Strings.Finance.perMonth2) \(Money.string(cents: -Int((Double(total) / 12).rounded())))")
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
