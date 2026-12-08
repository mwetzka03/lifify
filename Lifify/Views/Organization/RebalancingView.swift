import LififyCore
import LififyFinance
import SwiftData
import SwiftUI

/// Sets the target split of the depot and shows how far each position is off.
struct RebalancingView: View {
    @Query(sort: \PortfolioHolding.name) private var holdings: [PortfolioHolding]
    /// Bumped after each target change, so the rows are built again.
    @State private var revision = 0

    var body: some View {
        let rows = Rebalancing.rows(holdings: holdings)
        let sum = Rebalancing.targetSum(Rebalancing.targets())
        return AppForm {
            Section {
                ForEach(rows) { targetRow($0) }
            } header: {
                Text(L("Zielaufteilung", "Target split"))
            } footer: {
                Text(L("Summe \(RebalanceFormat.percent(sum)). Sie sollte 100 % ergeben.",
                       "Total \(RebalanceFormat.percent(sum)). It should add up to 100 %."))
                    .foregroundStyle(sum == 10_000 || sum == 0 ? Color.secondary : Color.red)
            }
            if sum > 0 {
                Section {
                    ForEach(rows) { RebalanceDeviationRow(row: $0) }
                } header: {
                    Text(L("Abweichungen", "Deviations"))
                } footer: {
                    Text(L(
                        "Ab \(RebalanceFormat.percent(Rebalancing.toleranceBasisPoints)) Abweichung zeigt Lifify einen Kauf oder Verkauf zum Ausgleich. Werte von heute, ohne Gebühren und Steuern.",
                        "From a gap of \(RebalanceFormat.percent(Rebalancing.toleranceBasisPoints)), Lifify shows a buy or sell to even out. Today's values, without fees and taxes."
                    ))
                }
            }
        }
        .id(revision)
        .navigationTitle(L("Rebalancing", "Rebalancing"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// One position with a percent field for its target.
    private func targetRow(_ row: RebalanceRow) -> some View {
        HStack {
            Text(row.name).lineLimit(1)
            Spacer()
            TextField("0", value: Binding(
                get: { Double(row.targetBasisPoints) / 100 },
                set: { Rebalancing.setTarget(Int(($0 * 100).rounded()), for: row.id); revision += 1 }
            ), format: .number.precision(.fractionLength(0...1)))
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.trailing)
            .frame(width: 64)
            Text("%").foregroundStyle(.secondary)
        }
    }
}

/// One position's share against its target and the trade that evens it out.
private struct RebalanceDeviationRow: View {
    let row: RebalanceRow

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(row.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                Spacer()
                trade
            }
            Text(L("Ist \(RebalanceFormat.percent(row.currentBasisPoints)) · Ziel \(RebalanceFormat.percent(row.targetBasisPoints))",
                   "Now \(RebalanceFormat.percent(row.currentBasisPoints)) · Target \(RebalanceFormat.percent(row.targetBasisPoints))"))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// Buy in green, sell in red, or a quiet note while the gap is small.
    @ViewBuilder
    private var trade: some View {
        if row.isOff {
            Text(row.tradeCents > 0
                 ? L("Kaufen \(Money.string(cents: row.tradeCents))", "Buy \(Money.string(cents: row.tradeCents))")
                 : L("Verkaufen \(Money.string(cents: -row.tradeCents))", "Sell \(Money.string(cents: -row.tradeCents))"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(row.tradeCents > 0 ? Color.green : Color.red)
        } else {
            Text(L("Im Rahmen", "Within range")).font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// The link to rebalancing, with the number of positions that are off.
struct RebalancingLinkLabel: View {
    let holdings: [PortfolioHolding]

    var body: some View {
        let off = Rebalancing.offTarget(Rebalancing.rows(holdings: holdings)).count
        HStack {
            Label(L("Rebalancing", "Rebalancing"), systemImage: "scale.3d")
            Spacer()
            if off > 0 {
                Text(L("\(off) weichen ab", "\(off) off target"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.orange)
            }
        }
    }
}

/// Percent texts of basis points, such as "42,5 %".
enum RebalanceFormat {
    /// Formats basis points as a percent with at most one decimal.
    static func percent(_ basisPoints: Int) -> String {
        "\((Double(basisPoints) / 100).formatted(.number.precision(.fractionLength(0...1)))) %"
    }
}
