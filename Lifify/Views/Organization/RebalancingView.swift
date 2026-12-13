import LififyCore
import LififyFinance
import SwiftData
import SwiftUI

/// Everything the rebalancing screens read from the depot at once: positions, classes, targets,
/// and the country split of each position.
@MainActor
struct RebalanceSnapshot {
    let rows: [RebalanceRow]
    let classes: [String: AssetClass]
    let classTargets: [AssetClass: Int]
    let countryTargets: [String: Int]
    let positions: [LookThroughPosition]
    let exposure: [String: [String: Double]]

    /// Reads the depot and the stored targets.
    init(holdings: [PortfolioHolding]) {
        rows = Rebalancing.rows(holdings: holdings).filter { $0.valueCents > 0 || $0.targetBasisPoints > 0 }
        classes = holdings.reduce(into: [String: AssetClass]()) { result, holding in
            result[holding.symbol.isEmpty ? holding.id.uuidString : holding.symbol] = AssetClass.of(holding)
        }
        classTargets = ClassRebalancing.classTargets(classes: classes)
        countryTargets = ClassRebalancing.countryTargets()
        let valued = holdings.compactMap { holding -> (PortfolioHolding, Int)? in
            let cents = HoldingMaintenance.marketValue(of: holding, through: FinanceClock.now, holdings: holdings)
            return cents > 0 ? (holding, cents) : nil
        }
        positions = LookThroughPosition.make(valued, funds: Set(holdings.filter(FundDetection.isFund).map(\.symbol)))
        exposure = ClassRebalancing.exposure(positions: positions, codes: Array(countryTargets.keys))
    }

    /// The stored position targets by ISIN.
    var targets: [String: Int] { Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0.targetBasisPoints) }) }

    /// Whether any position has a target.
    var hasTargets: Bool { rows.contains { $0.targetBasisPoints > 0 } }

    /// Where the target split and the class or country targets disagree.
    var warnings: [RebalanceWarning] {
        CountryWeighting.warnings(
            targets: targets, classes: classes, classTargets: classTargets, exposure: exposure,
            countryTargets: countryTargets, labels: countryTargets.keys.reduce(into: [:]) { $0[$1] = CountryNames.display(code: $1) ?? $1 },
            tolerance: RebalanceOptions.toleranceBasisPoints
        )
    }

    /// The country share the target split gives, in basis points.
    func projectedShare(code: String) -> Int {
        let reached = CountryWeighting.projected(weights: targets.mapValues(Double.init), exposure: exposure, codes: [code])
        return Int((reached[code] ?? 0).rounded())
    }

    /// The rows of one class.
    func rows(of kind: AssetClass) -> [RebalanceRow] {
        rows.filter { classes[$0.id] == kind }
    }
}

/// Sets the target split: first by asset class and country, then spread over the positions
/// automatically and fine-tuned by hand, with a warning wherever the split misses a target.
struct RebalancingView: View {
    @Query(sort: \PortfolioHolding.name) private var holdings: [PortfolioHolding]
    /// Bumped after each change, so the screen reads the stored targets again. The form is not
    /// rebuilt with it, so a field keeps its focus while typing.
    @State private var revision = 0

    var body: some View {
        let _ = revision
        let snapshot = RebalanceSnapshot(holdings: holdings)
        return AppForm {
            if !snapshot.hasTargets { introSection(snapshot) }
            classSection(snapshot)
            CountryTargetSection(snapshot: snapshot, revision: $revision)
            distributeSection(snapshot)
            warningSection(snapshot.warnings)
            ForEach(AssetClass.allCases.filter { (snapshot.classTargets[$0] ?? 0) > 0 }) { kind in
                positionSection(kind, snapshot: snapshot)
            }
            if snapshot.hasTargets { balancingLink }
        }
        .navigationTitle(L("Rebalancing", "Rebalancing"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The explanation and the shortcut that takes today's split as the target.
    private func introSection(_ snapshot: RebalanceSnapshot) -> some View {
        Section {
            Text(L(
                "Leg fest, wie viel Prozent des Depots auf ETFs, Aktien und Krypto und auf einzelne Länder entfallen sollen. Lifify verteilt das auf deine Positionen; danach kannst du jede Position von Hand anpassen.",
                "Set which percent of the depot should go to ETFs, stocks, and crypto and to single countries. Lifify spreads that over your positions; then you can adjust each one by hand."
            ))
            .font(.subheadline)
            Button(L("Heutige Aufteilung als Ziel übernehmen", "Use today's split as target")) {
                Rebalancing.adoptCurrentSplit(snapshot.rows)
                revision += 1
            }
            .disabled(snapshot.rows.allSatisfy { $0.valueCents == 0 })
        }
    }

    /// One field per asset class the depot holds, with today's share.
    private func classSection(_ snapshot: RebalanceSnapshot) -> some View {
        let total = snapshot.rows.reduce(0) { $0 + $1.valueCents }
        let present = AssetClass.allCases.filter { !snapshot.rows(of: $0).isEmpty }
        let sum = present.reduce(0) { $0 + (snapshot.classTargets[$1] ?? 0) }
        return Section {
            ForEach(present) { kind in
                let value = snapshot.rows(of: kind).reduce(0) { $0 + $1.valueCents }
                let today = total > 0 ? Int((Double(value) * 10_000 / Double(total)).rounded()) : 0
                RebalanceTargetLine(title: kind.label, detail: L("Heute \(RebalanceFormat.percent(today)) · \(Money.string(cents: value))",
                                                                  "Today \(RebalanceFormat.percent(today)) · \(Money.string(cents: value))"),
                                    basisPoints: snapshot.classTargets[kind] ?? 0) {
                    ClassRebalancing.setClassTarget($0, for: kind, rows: snapshot.rows, classes: snapshot.classes)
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

    /// The button that spreads class and country targets over the positions.
    private func distributeSection(_ snapshot: RebalanceSnapshot) -> some View {
        Section {
            Button(L("Positionen automatisch verteilen", "Spread over positions automatically")) {
                ClassRebalancing.distributeByCountries(rows: snapshot.rows, classes: snapshot.classes, exposure: snapshot.exposure)
                revision += 1
            }
            .disabled(snapshot.classTargets.values.reduce(0, +) == 0)
        } header: {
            InfoHeader(L("Automatisch verteilen", "Spread automatically"), info: L(
                "Jede Klasse behält ihr Ziel. Innerhalb der Klasse bekommen Positionen mehr Gewicht, die Länder unter ihrem Ziel enthalten, und weniger, die Länder über ihrem Ziel enthalten. Ausgangspunkt ist das heutige Gewicht. Deine Handeingaben werden dabei überschrieben.",
                "Each class keeps its target. Within a class, positions holding countries below their target gain weight and those holding countries above it lose weight, starting from today's weights. This replaces your manual entries."
            ))
        }
    }

    /// The disagreements between the target split and the class and country targets.
    @ViewBuilder
    private func warningSection(_ warnings: [RebalanceWarning]) -> some View {
        if !warnings.isEmpty {
            Section {
                ForEach(warnings) { warning in
                    Label(RebalanceFormat.text(warning), systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.orange)
                }
            } header: {
                Text(L("Hinweise", "Notes"))
            }
        }
    }

    /// The positions of one class, each with its share of the class.
    private func positionSection(_ kind: AssetClass, snapshot: RebalanceSnapshot) -> some View {
        let rows = snapshot.rows(of: kind)
        let classTarget = snapshot.classTargets[kind] ?? 0
        let classValue = rows.reduce(0) { $0 + $1.valueCents }
        let sum = rows.reduce(0) { $0 + ClassSplit.classShare(depotShare: $1.targetBasisPoints, classTarget: classTarget) }
        return Section {
            ForEach(rows) { row in
                let today = classValue > 0 ? Int((Double(row.valueCents) * 10_000 / Double(classValue)).rounded()) : 0
                RebalanceTargetLine(title: row.name, detail: L("Heute \(RebalanceFormat.percent(today)) der Klasse · Depot-Ziel \(RebalanceFormat.percent(row.targetBasisPoints))",
                                                                "Today \(RebalanceFormat.percent(today)) of the class · depot target \(RebalanceFormat.percent(row.targetBasisPoints))"),
                                    basisPoints: ClassSplit.classShare(depotShare: row.targetBasisPoints, classTarget: classTarget)) {
                    ClassRebalancing.setShareInClass($0, row: row, classTarget: classTarget)
                    revision += 1
                }
            }
            Button(L("Nach heutigem Gewicht verteilen", "Split by today's weights")) {
                ClassRebalancing.distributeByWeight(kind, rows: snapshot.rows, classes: snapshot.classes)
                revision += 1
            }
        } header: {
            InfoHeader("\(kind.label) · \(RebalanceFormat.percent(classTarget))", info: L(
                "Die Ziele hier sind Anteile innerhalb der Klasse: 100 % ist die ganze Klasse, nicht das ganze Depot. Zusammen sollten sie 100 % ergeben.",
                "These targets are shares within the class: 100 % is the whole class, not the whole portfolio. Together they should add up to 100 %."
            ))
        } footer: {
            Text(L("Summe \(RebalanceFormat.percent(sum))", "Total \(RebalanceFormat.percent(sum))"))
                .foregroundStyle(abs(sum - 10_000) <= 10 ? Color.secondary : Color.red)
        }
    }

    /// The link to the page with trades or savings rates.
    private var balancingLink: some View {
        Section {
            NavigationLink(value: FinanceRoute.rebalanceBalancing) {
                Label(L("Ausgleich ansehen", "See how to balance"), systemImage: "arrow.left.arrow.right")
            }
        } header: {
            InfoHeader(L("Ausgleich", "Balancing"), info: L("Kaufen und verkaufen oder über Sparraten, mit Anker und Wochenrate.",
                   "Buy and sell or through savings rates, with anchor and weekly rate."))
        }
    }
}

/// One line with a title, a detail, and a percent field.
struct RebalanceTargetLine: View {
    let title: String
    let detail: String
    let basisPoints: Int
    let onCommit: (Int) -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).lineLimit(1)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            PercentField(basisPoints: basisPoints, onCommit: onCommit)
        }
    }
}

/// Country targets: today's share and what the target split would give.
private struct CountryTargetSection: View {
    let snapshot: RebalanceSnapshot
    @Binding var revision: Int

    var body: some View {
        let checks = DepotBreakdown.countryChecks(targets: snapshot.countryTargets, positions: snapshot.positions)
        let choices = DepotBreakdown.countryCodes(positions: snapshot.positions).filter { choice in !checks.contains { $0.code == choice.code } }
        Section {
            ForEach(checks) { check in
                RebalanceTargetLine(title: check.label, detail: detail(check), basisPoints: check.targetBasisPoints) {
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
            InfoHeader(L("Ziel je Land", "Target per country"), info: L(
                "Anteil am ganzen Depot. Länder ohne Ziel sind frei. 0 % entfernt ein Land. Die Länder stammen aus den ETF-Daten (Einstellungen › ETF-Daten) und bei Aktien aus der ISIN.",
                "Share of the whole depot. Countries without a target are free. 0 % removes a country. The countries come from the ETF data (Settings › ETF data) and, for stocks, from the ISIN."
            ))
        }
    }

    /// Today's share and the share of the target split.
    private func detail(_ check: CountryCheck) -> String {
        let today = RebalanceFormat.percent(Int((check.fraction * 10_000).rounded()))
        let planned = RebalanceFormat.percent(snapshot.projectedShare(code: check.code))
        return L("Heute \(today) · mit Zielaufteilung \(planned)", "Today \(today) · with target split \(planned)")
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

/// Percent texts of basis points and the warning sentences.
enum RebalanceFormat {
    /// Formats basis points as a percent with at most two decimals, such as "42,5 %".
    static func percent(_ basisPoints: Int) -> String {
        "\((Double(basisPoints) / 100).formatted(.number.precision(.fractionLength(0...2)).locale(AppDate.locale))) %"
    }

    /// The sentence of one warning.
    static func text(_ warning: RebalanceWarning) -> String {
        switch warning {
        case let .classSum(sum):
            return L("Die Klassen ergeben \(percent(sum)) statt 100 %.", "The classes add up to \(percent(sum)) instead of 100 %.")
        case let .classSplit(kind, sum):
            return L("\(kind.label): Die Positionen ergeben \(percent(sum)) der Klasse statt 100 %.",
                     "\(kind.label): the positions add up to \(percent(sum)) of the class instead of 100 %.")
        case let .country(label, projected, target):
            let gap = percent(abs(projected - target))
            return projected > target
                ? L("\(label): Die Zielaufteilung ergibt \(percent(projected)), Ziel \(percent(target)). \(gap) zu viel.",
                    "\(label): the target split gives \(percent(projected)), target \(percent(target)). \(gap) too much.")
                : L("\(label): Die Zielaufteilung ergibt \(percent(projected)), Ziel \(percent(target)). \(gap) zu wenig.",
                    "\(label): the target split gives \(percent(projected)), target \(percent(target)). \(gap) too little.")
        case let .countrySum(sum):
            return L("Die Länderziele ergeben \(percent(sum)), mehr als 100 %.", "The country targets add up to \(percent(sum)), more than 100 %.")
        }
    }
}
