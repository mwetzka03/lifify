import LififyCore
import LififyFinance
import SwiftData
import SwiftUI

/// The cost ratio (TER) of each fund and what the depot pays for them per year.
struct FundCostView: View {
    @Query(sort: \PortfolioHolding.name) private var holdings: [PortfolioHolding]
    /// Bumped after each change, so the summary is built again.
    @State private var revision = 0
    /// Whether the missing ratios are being looked up.
    @State private var loading = false

    var body: some View {
        let _ = revision
        let summary = FundCosts.summary(holdings: holdings)
        AppForm {
            Section {
                LabeledContent(Strings.Finance.weightedCostRatio, value: summary.weightedPercent.map(Self.percent) ?? "–")
                LabeledContent(Strings.Finance.costPerYear) {
                    Text(Money.string(cents: -summary.yearlyCents)).foregroundStyle(.red).monospacedDigit()
                }
            } footer: {
                if !summary.missing.isEmpty {
                    Text(Strings.Finance.withoutACostRatioNotCounted(summary.missing.joined(separator: ", ")))
                }
            }
            Section {
                ForEach(summary.lines) { line($0) }
            } header: {
                InfoHeader(Strings.Finance.funds, info: Strings.Finance.onOpeningLififyFetchesTheOngoing)
            }
        }
        .navigationTitle(Strings.Finance.costRatio)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if loading { ProgressView() }
        }
        .task { await lookUpMissing() }
    }

    /// Fills in the ratios Yahoo Finance knows for funds that have none yet.
    private func lookUpMissing() async {
        loading = true
        if await FundCostFetcher.fillMissing(holdings: holdings) > 0 { revision += 1 }
        loading = false
    }

    /// One fund with its value, yearly cost, and a percent field for its ratio.
    private func line(_ line: FundCostLine) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(line.name).lineLimit(1)
                Text(caption(line)).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            PercentField(percent: line.percent, digits: 3) {
                FundCosts.setPercent($0, isin: line.id)
                revision += 1
            }
        }
    }

    /// The fund's value and, with a ratio, its yearly cost.
    private func caption(_ line: FundCostLine) -> String {
        let value = Money.string(cents: line.valueCents)
        guard let yearly = line.yearlyCents else { return value }
        return Strings.Finance.perYear(value, Money.string(cents: yearly))
    }

    /// A ratio such as "0,22 %".
    private static func percent(_ value: Double) -> String {
        "\(value.formatted(.number.precision(.fractionLength(2...3)))) %"
    }
}

/// The link to the cost ratio, with the weighted ratio once one is known.
struct FundCostLinkLabel: View {
    let holdings: [PortfolioHolding]

    var body: some View {
        let summary = FundCosts.summary(holdings: holdings)
        HStack {
            Label(Strings.Finance.costRatio, systemImage: "percent")
            Spacer()
            if let percent = summary.weightedPercent {
                Text("\(percent.formatted(.number.precision(.fractionLength(2)))) %")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
    }
}
