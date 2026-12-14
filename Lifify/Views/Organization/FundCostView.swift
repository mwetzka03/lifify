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
                InfoHeader(L("Fonds", "Funds"), info: L(
                    "Beim Öffnen holt Lifify die laufenden Kosten (TER) jedes Fonds ohne Wert von Yahoo Finance, so wie der Anbieter sie meldet. Fehlt einer oder stimmt er nicht, tipp rechts auf das Feld und trag ihn ein, z. B. 0,2; dein Wert wird nie überschrieben. Die Kosten werden täglich aus dem Fondsvermögen bezahlt, nicht gebucht. Beispiel: 10.000 € zu 0,2 % kosten 20 € im Jahr.",
                    "On opening, Lifify fetches the ongoing charges (TER) of each fund without one from Yahoo Finance, as the issuer reports them. If one is missing or wrong, tap the field on the right and enter it, such as 0.2; your value is never overwritten. The costs are paid daily out of the fund, not booked. Example: 10,000 € at 0.2 % cost 20 € a year."
                ))
            }
        }
        .navigationTitle(L("Kostenquote", "Cost ratio"))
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
