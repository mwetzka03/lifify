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
        .navigationTitle(Strings.Finance.rebalancing)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The explanation and the shortcut that takes today's split as the target.
    private func introSection(_ snapshot: RebalanceSnapshot) -> some View {
        Section {
            Text(Strings.Finance.setWhichPercentOfTheDepot)
            .font(.subheadline)
            Button(Strings.Finance.useTodaySSplitAsTarget) {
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
                RebalanceTargetLine(title: kind.label, detail: Strings.Finance.today(RebalanceFormat.percent(today), Money.string(cents: value)),
                                    basisPoints: snapshot.classTargets[kind] ?? 0) {
                    ClassRebalancing.setClassTarget($0, for: kind, rows: snapshot.rows, classes: snapshot.classes)
                    revision += 1
                }
            }
        } header: {
            Text(Strings.Finance.targetPerAssetClass)
        } footer: {
            Text(Strings.Finance.totalItShouldAddUpTo(RebalanceFormat.percent(sum)))
                .foregroundStyle(sum == 10_000 || sum == 0 ? Color.secondary : Color.red)
        }
    }

    /// The button that spreads class and country targets over the positions.
    private func distributeSection(_ snapshot: RebalanceSnapshot) -> some View {
        Section {
            Button(Strings.Finance.spreadOverPositionsAutomatically) {
                ClassRebalancing.distributeByCountries(rows: snapshot.rows, classes: snapshot.classes, exposure: snapshot.exposure)
                revision += 1
            }
            .disabled(snapshot.classTargets.values.reduce(0, +) == 0)
        } header: {
            InfoHeader(Strings.Finance.spreadAutomatically, info: Strings.Finance.eachClassKeepsItsTargetWithin)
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
                Text(Strings.Finance.notes)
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
                RebalanceTargetLine(title: row.name, detail: Strings.Finance.todayOfTheClassDepotTarget(RebalanceFormat.percent(today), RebalanceFormat.percent(row.targetBasisPoints)),
                                    basisPoints: ClassSplit.classShare(depotShare: row.targetBasisPoints, classTarget: classTarget)) {
                    ClassRebalancing.setShareInClass($0, row: row, classes: snapshot.classes)
                    revision += 1
                }
            }
            Button(Strings.Finance.splitByTodaySWeights) {
                ClassRebalancing.distributeByWeight(kind, rows: snapshot.rows, classes: snapshot.classes)
                revision += 1
            }
        } header: {
            InfoHeader("\(kind.label) · \(RebalanceFormat.percent(classTarget))", info: Strings.Finance.theseTargetsAreSharesWithinThe)
        } footer: {
            Text(Strings.Finance.total2(RebalanceFormat.percent(sum)))
                .foregroundStyle(abs(sum - 10_000) <= 10 ? Color.secondary : Color.red)
        }
    }

    /// The link to the page with trades or savings rates.
    private var balancingLink: some View {
        Section {
            NavigationLink(value: FinanceRoute.rebalanceBalancing) {
                Label(Strings.Finance.seeHowToBalance, systemImage: "arrow.left.arrow.right")
            }
        } header: {
            InfoHeader(Strings.Finance.balancing, info: Strings.Finance.buyAndSellOrThroughSavings)
        }
    }
}

/// One line with a title, a detail, and a percent field that saves when editing ends.
struct RebalanceTargetLine: View {
    /// The name of the class, position, or country.
    let title: String
    /// Today's share and further figures under the title.
    let detail: String
    /// The stored target in basis points.
    let basisPoints: Int
    /// Receives the typed target in basis points once editing ends.
    let onCommit: (Int) -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).lineLimit(1)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            // Saving a class target respreads its positions, so an intermediate "0" or "3" on the
            // way to "35" must not be saved.
            PercentField(basisPoints: basisPoints, mode: .whenDone, onCommit: onCommit)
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
                Menu(Strings.Finance.addCountry) {
                    ForEach(choices, id: \.code) { choice in
                        Button(choice.label) {
                            ClassRebalancing.setCountryTarget(choice.basisPoints, code: choice.code)
                            revision += 1
                        }
                    }
                }
            }
        } header: {
            InfoHeader(Strings.Finance.targetPerCountry, info: Strings.Finance.shareOfTheWholeDepotCountries)
        }
    }

    /// Today's share and the share of the target split.
    private func detail(_ check: CountryCheck) -> String {
        let today = RebalanceFormat.percent(Int((check.fraction * 10_000).rounded()))
        let planned = RebalanceFormat.percent(snapshot.projectedShare(code: check.code))
        return Strings.Finance.todayWithTargetSplit(today, planned)
    }
}

/// The link to rebalancing, with the number of positions that are off.
struct RebalancingLinkLabel: View {
    let holdings: [PortfolioHolding]

    var body: some View {
        let off = Rebalancing.offTarget(Rebalancing.rows(holdings: holdings)).count
        HStack {
            Label(Strings.Finance.rebalancing, systemImage: "scale.3d")
            Spacer()
            if off > 0 {
                Text(Strings.Finance.offTarget(off))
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
            return Strings.Finance.theClassesAddUpToInstead(percent(sum))
        case let .classSplit(kind, sum):
            return Strings.Finance.thePositionsAddUpToOf(kind.label, percent(sum))
        case let .country(label, projected, target):
            let gap = percent(abs(projected - target))
            return projected > target
                ? Strings.Finance.theTargetSplitGivesTargetToo(label, percent(projected), percent(target), gap)
                : Strings.Finance.theTargetSplitGivesTargetToo2(label, percent(projected), percent(target), gap)
        case let .countrySum(sum):
            return Strings.Finance.theCountryTargetsAddUpTo(percent(sum))
        }
    }
}
