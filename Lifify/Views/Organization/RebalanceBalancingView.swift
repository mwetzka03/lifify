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

/// Shows how to reach the target split: the buy and sell amounts, or the weekly savings rates,
/// optionally measured from an anchor position.
struct RebalanceBalancingView: View {
    @Query(sort: \PortfolioHolding.name) private var holdings: [PortfolioHolding]
    @State private var mode = RebalanceMode.trades
    /// Bumped after each change, so the screen reads the stored options again.
    @State private var revision = 0

    var body: some View {
        let _ = revision
        let snapshot = RebalanceSnapshot(holdings: holdings)
        return AppForm {
            anchorSection(snapshot.rows)
            Section {
                Picker(L("Ausgleich", "Balancing"), selection: $mode) {
                    ForEach(RebalanceMode.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            if mode == .trades {
                RebalanceTradesSections(rows: snapshot.rows)
            } else {
                RebalanceSavingsSections(snapshot: snapshot, revision: $revision)
            }
        }
        .navigationTitle(L("Ausgleich", "Balancing"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The choice of the anchor position.
    private func anchorSection(_ rows: [RebalanceRow]) -> some View {
        let candidates = rows.filter { $0.targetBasisPoints > 0 && $0.valueCents > 0 }
        let anchor = Binding<String>(
            get: { RebalanceOptions.anchor ?? "" },
            set: { RebalanceOptions.anchor = $0.isEmpty ? nil : $0; revision += 1 }
        )
        return Section {
            Picker(L("Anker", "Anchor"), selection: anchor) {
                Text(L("Kein Anker", "No anchor")).tag("")
                ForEach(candidates) { Text($0.name).tag($0.id) }
            }
        } header: {
            InfoHeader(L("Anker", "Anchor"), info: L(
                "Der Anker bleibt, wie er ist, und legt das Ziel-Depot fest: Anker-Wert ÷ Anker-Ziel. Ist der MSCI World 10.000 € wert bei 50 % Ziel, rechnet Lifify mit 20.000 € und zeigt, was die übrigen Positionen dafür brauchen.",
                "The anchor stays as it is and sets the target depot: anchor value ÷ anchor target. If the MSCI World is worth 10,000 € at a 50 % target, Lifify works with 20,000 € and shows what the other positions need."
            ))
        }
    }
}

/// The buy and sell amounts that even out each position.
private struct RebalanceTradesSections: View {
    let rows: [RebalanceRow]

    var body: some View {
        let buy = rows.filter(\.isOff).reduce(0) { $0 + max($1.tradeCents, 0) }
        let sell = rows.filter(\.isOff).reduce(0) { $0 + max(-$1.tradeCents, 0) }
        Section {
            LabeledContent(L("Kaufen", "Buy")) { Text(Money.string(cents: buy)).foregroundStyle(.green).monospacedDigit() }
            LabeledContent(L("Verkaufen", "Sell")) { Text(Money.string(cents: sell)).foregroundStyle(.red).monospacedDigit() }
        }
        Section {
            ForEach(rows) { RebalanceDeviationRow(row: $0) }
        } header: {
            InfoHeader(L("Positionen", "Positions"), info: L(
                "Im Rahmen ist eine Position bis \(RebalanceFormat.percent(RebalanceOptions.toleranceBasisPoints)) Abweichung (Einstellungen › Depot). Werte von heute, ohne Gebühren und Steuern.",
                "A position is within range up to a gap of \(RebalanceFormat.percent(RebalanceOptions.toleranceBasisPoints)) (Settings › Depot). Today's values, without fees and taxes."
            ))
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

    /// Buy in green, sell in red, the anchor, or a quiet note while the gap is small.
    @ViewBuilder
    private var trade: some View {
        if row.isAnchor {
            Label(L("Anker", "Anchor"), systemImage: "anchor").font(.caption.weight(.semibold)).appAccentForeground()
        } else if row.isOff {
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

/// How to split the weekly plan money so underweight positions catch up without selling.
private struct RebalanceSavingsSections: View {
    let snapshot: RebalanceSnapshot
    @Binding var revision: Int

    var body: some View {
        let rates = SavingsRebalance.currentRates(SavingsPlanStore.all())
        let weekly = RebalanceOptions.weeklyBudgetCents ?? rates.values.reduce(0, +)
        let plan = SavingsRebalance.plan(SavingsRebalanceInput(
            rows: snapshot.rows, weeklyCents: weekly, currentRates: rates, eligible: eligible,
            anchor: RebalanceOptions.anchor, anchorWeeklyCents: RebalanceOptions.anchorWeeklyCents
        ))
        settingsSection(weekly: weekly)
        Section {
            ForEach(plan.lines) { line($0) }
        } header: {
            Text(L("Sparraten pro Woche", "Savings per week"))
        } footer: {
            Text(footer(plan))
        }
    }

    /// The ISINs of the classes the savings rates may feed.
    private var eligible: Set<String> {
        let classes = RebalanceOptions.savedClasses
        return Set(snapshot.rows.filter { snapshot.classes[$0.id].map(classes.contains) ?? false }.map(\.id))
    }

    /// The weekly money, the anchor's rate, and which classes are saved.
    private func settingsSection(weekly: Int) -> some View {
        Section {
            LabeledContent(L("Höchstens pro Woche", "At most per week")) {
                EuroField(cents: weekly) { RebalanceOptions.weeklyBudgetCents = $0; revision += 1 }
            }
            if RebalanceOptions.anchor != nil {
                LabeledContent(L("Davon für den Anker", "Of that for the anchor")) {
                    EuroField(cents: RebalanceOptions.anchorWeeklyCents) { RebalanceOptions.anchorWeeklyCents = $0 ?? 0; revision += 1 }
                }
            }
            Toggle(L("Aktien mit besparen", "Also save into stocks"), isOn: Binding(get: { RebalanceOptions.savesStocks }, set: { RebalanceOptions.savesStocks = $0; revision += 1 }))
            Toggle(L("Krypto mit besparen", "Also save into crypto"), isOn: Binding(get: { RebalanceOptions.savesCrypto }, set: { RebalanceOptions.savesCrypto = $0; revision += 1 }))
        } header: {
            InfoHeader(L("Sparbudget", "Savings budget"), info: L("ETFs werden immer bespart. Ein Monat hat vier Ausführungen, wie bei Trade Republic. Leer lassen nimmt die heutigen Sparpläne.",
                   "ETFs are always saved. A month has four executions, as at Trade Republic. Leave empty to use today's savings plans."))
        }
    }

    /// One position: its rate today, during the catch-up, and afterwards.
    private func line(_ line: SavingsRebalanceLine) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                if line.isAnchor { Image(systemName: "anchor").appAccentForeground() }
                Text(line.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                Spacer()
                Text(Money.string(cents: line.catchUpWeeklyCents)).font(.subheadline.weight(.semibold)).monospacedDigit()
            }
            Text(L("Heute \(Money.string(cents: line.currentWeeklyCents)) · danach \(Money.string(cents: line.keepWeeklyCents))",
                   "Today \(Money.string(cents: line.currentWeeklyCents)) · afterwards \(Money.string(cents: line.keepWeeklyCents))"))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// The time until the targets and the positions that get no money.
    private func footer(_ plan: SavingsRebalancePlan) -> String {
        var parts: [String] = []
        if plan.lines.isEmpty {
            parts.append(L("Ohne Geld pro Woche oder ohne besparte Position mit Ziel gibt es nichts zu verteilen.",
                           "Without money per week or a saved position with a target there is nothing to split."))
        } else if let weeks = plan.weeks, let months = plan.months {
            parts.append(weeks == 0
                ? L("Die Ziele sind schon erreicht; die Raten danach halten die Aufteilung.", "The targets are already met; the rates afterwards keep the split.")
                : L("Mit \(Money.string(cents: plan.weeklyCents)) pro Woche sind die Ziele nach etwa \(weeks) Wochen (\(months) Monaten) erreicht, ohne zu verkaufen. Heutige Kurse, ohne Kursentwicklung.",
                    "With \(Money.string(cents: plan.weeklyCents)) a week the targets are reached after about \(weeks) weeks (\(months) months), without selling. Today's prices, without price changes."))
        } else {
            parts.append(L("Mit diesem Betrag dauert es länger als zehn Jahre; die Raten zeigen die Richtung.",
                           "With this amount it takes more than ten years; the rates show the direction."))
        }
        if !plan.notSaved.isEmpty {
            parts.append(L("Nicht bespart: \(plan.notSaved.joined(separator: ", ")).", "Not saved: \(plan.notSaved.joined(separator: ", "))."))
        }
        if !plan.sellOnly.isEmpty {
            parts.append(L("Ohne Ziel und nur durch Verkauf kleiner: \(plan.sellOnly.joined(separator: ", ")).",
                           "No target, so only a sale makes them smaller: \(plan.sellOnly.joined(separator: ", "))."))
        }
        parts.append(L("Gespeichert wird nichts; die Sparpläne änderst du selbst.", "Nothing is stored; you change the savings plans yourself."))
        return parts.joined(separator: " ")
    }
}

/// The rebalancing tolerance for the depot settings.
struct RebalanceToleranceRow: View {
    @State private var basisPoints = RebalanceOptions.toleranceBasisPoints

    var body: some View {
        Stepper(value: $basisPoints, in: 5...500, step: 5) {
            LabeledContent(L("Rebalancing-Toleranz", "Rebalancing tolerance"), value: "± \(RebalanceFormat.percent(basisPoints))")
        }
        .onChange(of: basisPoints) { _, value in RebalanceOptions.toleranceBasisPoints = value }
    }
}
