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

/// Sets the target split of the depot by asset class, then within each class, checks country
/// targets, and shows how far each position is off.
struct RebalancingView: View {
    @Query(sort: \PortfolioHolding.name) private var holdings: [PortfolioHolding]
    /// Bumped after each target change, so the screen reads the stored targets again. The form
    /// is not rebuilt with it, so a field keeps its focus while typing.
    @State private var revision = 0
    @State private var mode = RebalanceMode.trades

    var body: some View {
        let _ = revision
        let rows = Rebalancing.rows(holdings: holdings).filter { $0.valueCents > 0 || $0.targetBasisPoints > 0 }
        let classes = classMap
        let classTargets = ClassRebalancing.classTargets(classes: classes)
        let sum = Rebalancing.targetSum(Rebalancing.targets())
        return AppForm {
            if sum == 0 { introSection(rows) }
            classSection(rows, classes: classes, targets: classTargets)
            ForEach(AssetClass.allCases.filter { (classTargets[$0] ?? 0) > 0 }) { kind in
                positionSection(kind, rows: rows.filter { classes[$0.id] == kind }, classTarget: classTargets[kind] ?? 0, allRows: rows, classes: classes)
            }
            CountryTargetSection(holdings: holdings, revision: $revision)
            if sum > 0 { balancingSections(rows) }
        }
        .navigationTitle(L("Rebalancing", "Rebalancing"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The asset class of each position by ISIN.
    private var classMap: [String: AssetClass] {
        holdings.reduce(into: [String: AssetClass]()) { result, holding in
            result[holding.symbol.isEmpty ? holding.id.uuidString : holding.symbol] = AssetClass.of(holding)
        }
    }

    /// The explanation and the shortcut that takes today's split as the target.
    private func introSection(_ rows: [RebalanceRow]) -> some View {
        Section {
            Text(L(
                "Leg zuerst fest, wie viel Prozent des Depots auf ETFs, Aktien und Krypto entfallen sollen. Danach verteilst du jede Klasse auf ihre Positionen. Lifify vergleicht das mit heute und zeigt, was du kaufen oder verkaufen müsstest.",
                "First set which percent of the depot should go to ETFs, stocks, and crypto. Then split each class among its positions. Lifify compares that with today and shows what to buy or sell."
            ))
            .font(.subheadline)
            Button(L("Heutige Aufteilung als Ziel übernehmen", "Use today's split as target")) {
                Rebalancing.adoptCurrentSplit(rows)
                revision += 1
            }
            .disabled(rows.allSatisfy { $0.valueCents == 0 })
        }
    }

    /// One field per asset class the depot holds, with today's share.
    private func classSection(_ rows: [RebalanceRow], classes: [String: AssetClass], targets: [AssetClass: Int]) -> some View {
        let total = rows.reduce(0) { $0 + $1.valueCents }
        let present = AssetClass.allCases.filter { kind in rows.contains { classes[$0.id] == kind } }
        let sum = present.reduce(0) { $0 + (targets[$1] ?? 0) }
        return Section {
            ForEach(present) { kind in
                let value = rows.filter { classes[$0.id] == kind }.reduce(0) { $0 + $1.valueCents }
                let today = total > 0 ? Int((Double(value) * 10_000 / Double(total)).rounded()) : 0
                targetLine(kind.label, today: L("Heute \(RebalanceFormat.percent(today)) · \(Money.string(cents: value))",
                                                "Today \(RebalanceFormat.percent(today)) · \(Money.string(cents: value))"),
                           basisPoints: targets[kind] ?? 0) {
                    ClassRebalancing.setClassTarget($0, for: kind, rows: rows, classes: classes)
                    revision += 1
                }
            }
        } header: {
            Text(L("Ziel je Anlageklasse", "Target per asset class"))
        } footer: {
            Text(L("Summe \(RebalanceFormat.percent(sum)). Sie sollte 100 % ergeben.",
                   "Total \(RebalanceFormat.percent(sum)). It should add up to 100 %."))
                .foregroundStyle(sum == 10_000 || sum == 0 ? Color.secondary : Color.red)
        }
    }

    /// The positions of one class, each with its share of the class.
    private func positionSection(_ kind: AssetClass, rows: [RebalanceRow], classTarget: Int, allRows: [RebalanceRow], classes: [String: AssetClass]) -> some View {
        let classValue = rows.reduce(0) { $0 + $1.valueCents }
        let sum = rows.reduce(0) { $0 + ClassSplit.classShare(depotShare: $1.targetBasisPoints, classTarget: classTarget) }
        return Section {
            ForEach(rows) { row in
                let today = classValue > 0 ? Int((Double(row.valueCents) * 10_000 / Double(classValue)).rounded()) : 0
                targetLine(row.name, today: L("Heute \(RebalanceFormat.percent(today)) der Klasse · \(Money.string(cents: row.valueCents))",
                                              "Today \(RebalanceFormat.percent(today)) of the class · \(Money.string(cents: row.valueCents))"),
                           basisPoints: ClassSplit.classShare(depotShare: row.targetBasisPoints, classTarget: classTarget)) {
                    ClassRebalancing.setShareInClass($0, row: row, classTarget: classTarget)
                    revision += 1
                }
            }
            Button(L("Nach heutigem Gewicht verteilen", "Split by today's weights")) {
                ClassRebalancing.distributeByWeight(kind, rows: allRows, classes: classes)
                revision += 1
            }
        } header: {
            Text("\(kind.label) · \(RebalanceFormat.percent(classTarget))")
        } footer: {
            Text(L("Anteile innerhalb der Klasse. Summe \(RebalanceFormat.percent(sum)); sie sollte 100 % ergeben.",
                   "Shares within the class. Total \(RebalanceFormat.percent(sum)); it should add up to 100 %."))
                .foregroundStyle(abs(sum - 10_000) <= 10 ? Color.secondary : Color.red)
        }
    }

    /// The switch between trades and savings, with the chosen result.
    @ViewBuilder
    private func balancingSections(_ rows: [RebalanceRow]) -> some View {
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
}

/// One line with a title, today's share, and a percent field.
@MainActor
private func targetLine(_ title: String, today: String, basisPoints: Int, onCommit: @escaping (Int) -> Void) -> some View {
    HStack {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).lineLimit(1)
            Text(today).font(.caption).foregroundStyle(.secondary)
        }
        Spacer()
        PercentField(basisPoints: basisPoints, onCommit: onCommit)
    }
}

/// Country targets compared with today's split; they change no position target.
private struct CountryTargetSection: View {
    let holdings: [PortfolioHolding]
    @Binding var revision: Int

    var body: some View {
        let _ = revision
        let positions = LookThroughPosition.make(valued(), funds: Set(holdings.filter(FundDetection.isFund).map(\.symbol)))
        let checks = DepotBreakdown.countryChecks(targets: ClassRebalancing.countryTargets(), positions: positions)
        let choices = DepotBreakdown.countryCodes(positions: positions).filter { choice in !checks.contains { $0.code == choice.code } }
        Section {
            ForEach(checks) { check in
                targetLine(check.label, today: detail(check), basisPoints: check.targetBasisPoints) {
                    ClassRebalancing.setCountryTarget($0, code: check.code)
                    revision += 1
                }
            }
            if !choices.isEmpty {
                Menu(L("Land hinzufügen", "Add country")) {
                    ForEach(choices, id: \.code) { choice in
                        Button(choice.label) {
                            ClassRebalancing.setCountryTarget(choice.basisPoints, code: choice.code)
                            revision += 1
                        }
                    }
                }
            }
        } header: {
            Text(L("Länder prüfen", "Check countries"))
        } footer: {
            Text(L(
                "Nur zum Vergleich: Ein ETF enthält viele Länder, deshalb ändern Länderziele keine Positionsziele. Lifify nennt die Position mit dem größten Anteil des Landes. 0 % entfernt ein Land. Die Länder stammen aus den ETF-Daten.",
                "For comparison only: an ETF holds many countries, so country targets change no position target. Lifify names the position with the largest share of the country. 0 % removes a country. The countries come from the ETF data."
            ))
        }
    }

    /// Today's share, the gap, and the position that would close it.
    private func detail(_ check: CountryCheck) -> String {
        let today = RebalanceFormat.percent(Int((check.fraction * 10_000).rounded()))
        guard abs(check.gapPoints) >= 1 else { return L("Heute \(today) · im Rahmen", "Today \(today) · within range") }
        let direction = check.gapPoints > 0
            ? L("zu wenig", "too little") : L("zu viel", "too much")
        let via = check.strongestPosition.map { check.gapPoints > 0 ? L(" · mehr über \($0)", " · more via \($0)") : "" } ?? ""
        return L("Heute \(today) · \(direction)", "Today \(today) · \(direction)") + via
    }

    /// The holdings with today's value.
    private func valued() -> [(PortfolioHolding, Int)] {
        holdings.compactMap { holding in
            let cents = HoldingMaintenance.marketValue(of: holding, through: FinanceClock.now, holdings: holdings)
            return cents > 0 ? (holding, cents) : nil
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
