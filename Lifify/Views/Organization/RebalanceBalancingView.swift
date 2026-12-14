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
        case .trades: Strings.Finance.withSales
        case .savings: Strings.Finance.throughSavings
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
                Picker(Strings.Finance.balancing, selection: $mode) {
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
        .navigationTitle(Strings.Finance.balancing)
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
            Picker(Strings.Finance.anchor, selection: anchor) {
                Text(Strings.Finance.noAnchor).tag("")
                ForEach(candidates) { Text($0.name).tag($0.id) }
            }
        } header: {
            InfoHeader(Strings.Finance.anchor, info: Strings.Finance.theAnchorStaysAsItIs)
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
            LabeledContent(Strings.Finance.buy2) { Text(Money.string(cents: buy)).foregroundStyle(.green).monospacedDigit() }
            LabeledContent(Strings.Finance.sell) { Text(Money.string(cents: sell)).foregroundStyle(.red).monospacedDigit() }
        }
        Section {
            ForEach(rows) { RebalanceDeviationRow(row: $0) }
        } header: {
            InfoHeader(Strings.Finance.positions, info: Strings.Finance.aPositionIsWithinRangeUp(RebalanceFormat.percent(RebalanceOptions.toleranceBasisPoints)))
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
            Text(Strings.Finance.nowTarget(RebalanceFormat.percent(row.currentBasisPoints), RebalanceFormat.percent(row.targetBasisPoints)))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// Buy in green, sell in red, the anchor, or a quiet note while the gap is small.
    @ViewBuilder
    private var trade: some View {
        if row.isAnchor {
            Label(Strings.Finance.anchor, systemImage: "anchor").font(.caption.weight(.semibold)).appAccentForeground()
        } else if row.isOff {
            Text(row.tradeCents > 0
                 ? Strings.Finance.buy3(Money.string(cents: row.tradeCents))
                 : Strings.Finance.sell3(Money.string(cents: -row.tradeCents)))
                .font(.caption.weight(.semibold))
                .foregroundStyle(row.tradeCents > 0 ? Color.green : Color.red)
        } else {
            Text(Strings.Finance.withinRange).font(.caption).foregroundStyle(.secondary)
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
            Text(Strings.Finance.savingsPerWeek)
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
            LabeledContent(Strings.Finance.atMostPerWeek) {
                EuroField(cents: weekly) { RebalanceOptions.weeklyBudgetCents = $0; revision += 1 }
            }
            if RebalanceOptions.anchor != nil {
                LabeledContent(Strings.Finance.ofThatForTheAnchor) {
                    EuroField(cents: RebalanceOptions.anchorWeeklyCents) { RebalanceOptions.anchorWeeklyCents = $0 ?? 0; revision += 1 }
                }
            }
            Toggle(Strings.Finance.alsoSaveIntoStocks, isOn: Binding(get: { RebalanceOptions.savesStocks }, set: { RebalanceOptions.savesStocks = $0; revision += 1 }))
            Toggle(Strings.Finance.alsoSaveIntoCrypto, isOn: Binding(get: { RebalanceOptions.savesCrypto }, set: { RebalanceOptions.savesCrypto = $0; revision += 1 }))
        } header: {
            InfoHeader(Strings.Finance.savingsBudget, info: Strings.Finance.etfsAreAlwaysSavedAMonth)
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
            Text(Strings.Finance.todayAfterwards(Money.string(cents: line.currentWeeklyCents), Money.string(cents: line.keepWeeklyCents)))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// The time until the targets and the positions that get no money.
    private func footer(_ plan: SavingsRebalancePlan) -> String {
        var parts: [String] = []
        if plan.lines.isEmpty {
            parts.append(Strings.Finance.withoutMoneyPerWeekOrA)
        } else if let weeks = plan.weeks, let months = plan.months {
            parts.append(weeks == 0
                ? Strings.Finance.theTargetsAreAlreadyMetThe
                : Strings.Finance.withAWeekTheTargetsAre(Money.string(cents: plan.weeklyCents), weeks, months))
        } else {
            parts.append(Strings.Finance.withThisAmountItTakesMore)
        }
        if !plan.notSaved.isEmpty {
            parts.append(Strings.Finance.notSaved(plan.notSaved.joined(separator: ", ")))
        }
        if !plan.sellOnly.isEmpty {
            parts.append(Strings.Finance.noTargetSoOnlyASale(plan.sellOnly.joined(separator: ", ")))
        }
        parts.append(Strings.Finance.nothingIsStoredYouChangeThe)
        return parts.joined(separator: " ")
    }
}

/// The rebalancing tolerance for the depot settings.
struct RebalanceToleranceRow: View {
    @State private var basisPoints = RebalanceOptions.toleranceBasisPoints

    var body: some View {
        Stepper(value: $basisPoints, in: 5...500, step: 5) {
            LabeledContent(Strings.Finance.rebalancingTolerance, value: "± \(RebalanceFormat.percent(basisPoints))")
        }
        .onChange(of: basisPoints) { _, value in RebalanceOptions.toleranceBasisPoints = value }
    }
}
