import LififyCore
import LififyFinance
import SwiftData
import SwiftUI

/// The cost ratio (TER) of each fund and what the depot pays for them per year.
struct FundCostView: View {
    @Query(sort: \PortfolioHolding.name) private var holdings: [PortfolioHolding]
    /// Bumped after each change, so the summary is built again.
    @State private var revision = 0

    var body: some View {
        let summary = FundCosts.summary(holdings: holdings)
        AppForm {
            Section {
                LabeledContent(L("Gewichtete Kostenquote", "Weighted cost ratio"), value: summary.weightedPercent.map(Self.percent) ?? "–")
                LabeledContent(L("Kosten pro Jahr", "Cost per year")) {
                    Text(Money.string(cents: -summary.yearlyCents)).foregroundStyle(.red).monospacedDigit()
                }
            } footer: {
                if !summary.missing.isEmpty {
                    Text(L("Ohne Kostenquote, nicht mitgezählt: \(summary.missing.joined(separator: ", ")).",
                           "Without a cost ratio, not counted: \(summary.missing.joined(separator: ", "))."))
                }
            }
            Section {
                ForEach(summary.lines) { line($0) }
            } header: {
                Text(L("Fonds", "Funds"))
            } footer: {
                Text(L(
                    "Die laufenden Kosten (TER) stehen im Factsheet oder Basisinformationsblatt des Fonds. Sie werden täglich aus dem Fondsvermögen bezahlt, nicht gebucht. Werte von heute.",
                    "The ongoing charges (TER) are in the fund's factsheet or key information document. They are paid daily out of the fund, not booked. Today's values."
                ))
            }
        }
        .id(revision)
        .navigationTitle(L("Kostenquote", "Cost ratio"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// One fund with its value, yearly cost, and a percent field for its ratio.
    private func line(_ line: FundCostLine) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(line.name).lineLimit(1)
                Text(caption(line)).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            TextField("–", value: Binding(
                get: { line.percent },
                set: { FundCosts.setPercent($0, isin: line.id); revision += 1 }
            ), format: .number.precision(.fractionLength(0...3)))
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.trailing)
            .frame(width: 64)
            Text("%").foregroundStyle(.secondary)
        }
    }

    /// The fund's value and, with a ratio, its yearly cost.
    private func caption(_ line: FundCostLine) -> String {
        let value = Money.string(cents: line.valueCents)
        guard let yearly = line.yearlyCents else { return value }
        return L("\(value) · \(Money.string(cents: yearly)) pro Jahr", "\(value) · \(Money.string(cents: yearly)) per year")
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
            Label(L("Kostenquote", "Cost ratio"), systemImage: "percent")
            Spacer()
            if let percent = summary.weightedPercent {
                Text("\(percent.formatted(.number.precision(.fractionLength(2)))) %")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
    }
}
