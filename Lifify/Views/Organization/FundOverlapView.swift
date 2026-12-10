import LififyCore
import LififyFinance
import SwiftUI

/// How far the depot's funds hold the same companies, as a list of pairs with the largest
/// overlap first. A matrix of numbers was hard to read on a phone.
struct FundOverlapView: View {
    let funds: [(name: String, constituents: [FundConstituent])]
    @AppStyle private var style

    var body: some View {
        let pairs = FundOverlap.pairs(funds)
        let shown = pairs.filter { $0.overlap >= 0.01 }
        List {
            Section {
                ForEach(shown) { pairRow($0) }
                if shown.isEmpty {
                    Text(L("Deine Fonds halten kaum dieselben Firmen.", "Your funds hardly hold the same companies."))
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text(L("Welche ETFs dasselbe kaufen", "Which ETFs buy the same"))
            } footer: {
                Text(footer(hidden: pairs.count - shown.count))
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(L("Überschneidung", "Overlap"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Two funds, a bar, and the overlap in words.
    private func pairRow(_ pair: FundOverlapPair) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(pair.first).font(.subheadline.weight(.semibold)).lineLimit(1)
            Text(pair.second).font(.subheadline).lineLimit(1)
            HStack(spacing: 8) {
                ProgressView(value: min(pair.overlap, 1))
                    .tint(style.accent)
                Text(pair.overlap.formatted(.percent.precision(.fractionLength(0))))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .frame(width: 44, alignment: .trailing)
            }
            Text(levelText(pair.level))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }

    /// What an overlap level means for the depot.
    private func levelText(_ level: FundOverlapPair.Level) -> String {
        switch level {
        case .strong: L("Stark: Die beiden kaufen großteils dieselben Firmen.", "Strong: the two mostly buy the same companies.")
        case .medium: L("Mittel: ein spürbarer gemeinsamer Teil.", "Medium: a noticeable shared part.")
        case .low: L("Gering: sie ergänzen sich.", "Low: they complement each other.")
        }
    }

    /// How the figure is calculated, and the pairs left out.
    private func footer(hidden: Int) -> String {
        var text = L(
            "Je Paar zählt Lifify für jede Firma, die beide Fonds halten, das kleinere Gewicht zusammen. 100 % heißt: gleiche Firmen mit gleichen Gewichten.",
            "For each pair Lifify adds up the smaller weight of every company both funds hold. 100 % means the same companies in the same weights."
        )
        if hidden > 0 {
            text += " " + L("\(hidden) Paare ohne Überschneidung sind ausgeblendet.", "\(hidden) pairs without overlap are hidden.")
        }
        return text
    }
}
