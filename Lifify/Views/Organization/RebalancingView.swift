import LififyCore
import LififyFinance
import SwiftData
import SwiftUI

/// How the depot reaches its targets: buying and selling, or only through the savings rates.
private enum RebalanceMode: String, CaseIterable, Identifiable {
    case trades, savings

    var id: String { rawValue }

    /// The label of the switch.
    var label: String {
        switch self {
        case .trades: L("Mit Verkauf", "With sales")
        case .savings: L("Über Sparraten", "Through savings")
        }
    }
}

/// Sets the target split of the depot and shows how far each position is off.
struct RebalancingView: View {
    @Query(sort: \PortfolioHolding.name) private var holdings: [PortfolioHolding]
    /// Bumped after each target change, so the rows are built again.
    @State private var revision = 0
    @State private var mode = RebalanceMode.trades

    var body: some View {
        let rows = Rebalancing.rows(holdings: holdings)
        let sum = Rebalancing.targetSum(Rebalancing.targets())
        return AppForm {
            if sum == 0 {
                Section {
                    Text(L(
                        "Trag je Position ein, wie viel Prozent des Depots sie ausmachen soll. Lifify vergleicht das mit dem heutigen Wert und zeigt, was du kaufen oder verkaufen müsstest. Solange kein Ziel gesetzt ist, steht überall 0.",
                        "Enter for each position which percent of the depot it should make up. Lifify compares that with today's value and shows what to buy or sell. While no target is set, every field shows 0."
                    ))
                    .font(.subheadline)
                    Button(L("Heutige Aufteilung als Ziel übernehmen", "Use today's split as target")) {
                        Rebalancing.adoptCurrentSplit(rows)
                        revision += 1
                    }
                    .disabled(rows.allSatisfy { $0.valueCents == 0 })
                }
            }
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
                    Picker(L("Ausgleich", "Balancing"), selection: $mode) {
                        ForEach(RebalanceMode.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                if mode == .trades {
                    tradesSection(rows)
                } else {
                    SavingsRebalanceSection(rows: rows)
                }
            }
        }
        .id(revision)
        .navigationTitle(L("Rebalancing", "Rebalancing"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The buy and sell amounts that even out each position.
    private func tradesSection(_ rows: [RebalanceRow]) -> some View {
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

    /// One position with a percent field for its target.
    private func targetRow(_ row: RebalanceRow) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(row.name).lineLimit(1)
                Text(L("Heute \(RebalanceFormat.percent(row.currentBasisPoints)) · \(Money.string(cents: row.valueCents))",
                       "Today \(RebalanceFormat.percent(row.currentBasisPoints)) · \(Money.string(cents: row.valueCents))"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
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

/// How to split the monthly plan money so underweight positions catch up without selling.
private struct SavingsRebalanceSection: View {
    let rows: [RebalanceRow]

    var body: some View {
        let rates = SavingsRebalance.currentRates(SavingsPlanStore.all())
        let plan = SavingsRebalance.plan(rows: rows, monthlyCents: rates.values.reduce(0, +), currentRates: rates)
        Section {
            if plan.monthlyCents == 0 {
                Text(L("Ohne aktiven Sparplan gibt es kein Geld zum Verteilen.", "Without an active savings plan there is no money to split."))
                    .foregroundStyle(.secondary)
            }
            ForEach(plan.lines) { line($0) }
        } header: {
            Text(L("Sparraten pro Monat", "Savings per month"))
        } footer: {
            Text(footer(plan))
        }
    }

    /// One position: its rate today, during the catch-up, and afterwards.
    private func line(_ line: SavingsRebalanceLine) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(line.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                Spacer()
                Text(Money.string(cents: line.catchUpMonthlyCents)).font(.subheadline.weight(.semibold)).monospacedDigit()
            }
            Text(L("Heute \(Money.string(cents: line.currentMonthlyCents)) · danach \(Money.string(cents: line.keepMonthlyCents))",
                   "Today \(Money.string(cents: line.currentMonthlyCents)) · afterwards \(Money.string(cents: line.keepMonthlyCents))"))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// The months until the targets, and the positions only a sale can bring down.
    private func footer(_ plan: SavingsRebalancePlan) -> String {
        var parts: [String] = []
        if let months = plan.months {
            parts.append(months == 0
                ? L("Die Ziele sind schon erreicht; die Raten danach halten die Aufteilung.", "The targets are already met; the rates afterwards keep the split.")
                : L("Mit \(Money.string(cents: plan.monthlyCents)) im Monat sind die Ziele nach etwa \(months) Monaten erreicht, ohne zu verkaufen. Heutige Kurse, ohne Kursentwicklung.",
                    "With \(Money.string(cents: plan.monthlyCents)) a month the targets are reached after about \(months) months, without selling. Today's prices, without price changes."))
        }
        if !plan.sellOnly.isEmpty {
            parts.append(L("Ohne Ziel und nur durch Verkauf kleiner: \(plan.sellOnly.joined(separator: ", ")).",
                           "No target, so only a sale makes them smaller: \(plan.sellOnly.joined(separator: ", "))."))
        }
        parts.append(L("Gespeichert wird nichts; die Sparpläne änderst du selbst.", "Nothing is stored; you change the savings plans yourself."))
        return parts.joined(separator: " ")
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
