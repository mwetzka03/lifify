import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// The full depot screen with all positions.
struct PortfolioView: View {
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var filters: FinanceFilterStore
    @Query(sort: \PortfolioHolding.name) private var holdings: [PortfolioHolding]
    @Query private var entries: [LedgerEntry]
    @Query private var forecasts: [IncomeForecast]
    @Query private var accounts: [Account]
    @AppStorage("portfolioPerformanceBasis") private var basis = PortfolioBasis.today.rawValue
    @AppStorage("portfolioPerformanceUnit") private var unit = PortfolioUnit.percent.rawValue
    @AppStorage("portfolioSort") private var sort = PortfolioSort.value.rawValue
    @State private var model = PortfolioScreenModel()
    @State private var showingNew = false
    @State private var edited: PortfolioHolding?
    @State private var selected: PortfolioHolding?
    @State private var isRefreshing = false
    @State private var savingsPlans: [SavingsPlanRecord] = []

    /// The day the depot is valued on: today in the running period, else the period's last day.
    private var day: Date {
        filters.projectionDay(entries: entries, forecasts: forecasts, accounts: accounts)
    }

    /// The last day of the selected period, up to which planned savings-plan buys are listed.
    private var listDay: Date {
        filters.forecastListDay(entries: entries, forecasts: forecasts, accounts: accounts)
    }

    /// The calculated depot for the selected period.
    private var snapshot: PortfolioSnapshot {
        model.snapshot(holdings: holdings, through: day, sort: sort)
    }

    var body: some View {
        let content = snapshot
        let closed = DerivativeTrades.closedProducts(entries: entries)
        return List {
            valueSection(content)
            Section {
                PortfolioOptionPicker<PortfolioBasis>(title: Strings.General.period, selection: $basis)
                PortfolioOptionPicker<PortfolioUnit>(title: Strings.Finance.unit, selection: $unit)
            }
            .appGlassRow()
            Section {
                PortfolioOptionPicker<PortfolioSort>(title: Strings.Finance.sort, selection: $sort)
            }
            .appGlassRow()
            linksSection(content)
            ForEach(content.rows) { holdingRow($0) }
            closedDerivativesSection(closed)
        }
        .overlay {
            if content.rows.isEmpty && savingsPlans.isEmpty && closed.isEmpty {
                ContentUnavailableView(Strings.Finance.noHoldings, systemImage: "chart.line.uptrend.xyaxis")
            }
        }
        .appGlassList()
        .navigationTitle(Strings.General.portfolio)
        .toolbar { toolbarButtons }
        .onAppear {
            HoldingMaintenance.backfillPurchaseDates(holdings)
            SavingsPlanRunner.bookDue(context: context)
            SavingsPlanFixedCosts.sync(context: context)
            savingsPlans = SavingsPlanStore.all()
        }
        .sheet(isPresented: $showingNew) { HoldingForm(holding: nil) }
        .sheet(item: $edited) { HoldingForm(holding: $0) }
        .sheet(item: $selected) { HoldingDetailView(holding: $0, day: day, listDay: listDay, holdings: holdings) }
    }

    /// The depot value with its selected gain.
    private func valueSection(_ content: PortfolioSnapshot) -> some View {
        Section {
            PortfolioValueHeader(content: content, basis: basis, unit: unit)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
        }
        .appGlassRow()
    }

    /// Links to the savings plans and the share chart, when there is something to show.
    @ViewBuilder
    private func linksSection(_ content: PortfolioSnapshot) -> some View {
        if !savingsPlans.isEmpty || !content.rows.isEmpty {
            Section {
                if !savingsPlans.isEmpty {
                    NavigationLink(value: FinanceRoute.savingsPlans) {
                        PortfolioLinkLabel.savingsPlans
                    }
                }
                if !content.rows.isEmpty {
                    NavigationLink(value: FinanceRoute.depotMore) { DepotTool.moreLabel }
                }
            }
            .appGlassRow()
        }
    }

    /// Derivative products whose position was sold completely, with the result of each round.
    @ViewBuilder
    private func closedDerivativesSection(_ closed: [ClosedDerivative]) -> some View {
        if !closed.isEmpty {
            Section {
                ForEach(closed) { ClosedDerivativeRow(closed: $0) }
            } header: {
                InfoHeader(Strings.Finance.closedDerivatives, info: Strings.Finance.closedDerivativesInfo)
            }
            .appGlassRow()
        }
    }

    /// One position with swipe actions.
    private func holdingRow(_ row: PortfolioRow) -> some View {
        Button {
            selected = row.holding
        } label: {
            PortfolioRowContent(row: row, basis: basis, unit: unit)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                HoldingMaintenance.deletePosition(row.holding, context: context)
            } label: {
                Label(Strings.General.delete, systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button {
                edited = row.holding
            } label: {
                Label(Strings.General.edit, systemImage: "pencil")
            }
            .appAccentTint()
        }
        .appGlassRow()
    }

    /// The refresh and add buttons.
    @ToolbarContentBuilder
    private var toolbarButtons: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button {
                Task {
                    isRefreshing = true
                    await MarketDataService.refresh(holdings: holdings, context: context)
                    isRefreshing = false
                }
            } label: {
                if isRefreshing { ProgressView() } else { Image(systemName: "arrow.clockwise") }
            }
            .disabled(isRefreshing || holdings.isEmpty)
            Button { showingNew = true } label: { Image(systemName: "plus") }
        }
    }
}

/// One closed derivative product: name, closing day, and realized result.
private struct ClosedDerivativeRow: View {
    let closed: ClosedDerivative

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(closed.title)
                    .lineLimit(1)
                Text(AppDate.numeric(closed.closedOn))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(Money.signed(cents: closed.differenceCents))
                .foregroundStyle(BookingClassification.differenceColor(closed.differenceCents))
        }
    }
}

/// A segmented control for one depot option, stored by raw value.
struct PortfolioOptionPicker<Option: PortfolioOption>: View {
    let title: String
    @Binding var selection: String

    var body: some View {
        Picker(title, selection: $selection) {
            ForEach(Array(Option.allCases)) { Text($0.label).tag($0.rawValue) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }
}

/// A gain in the selected basis and unit, green or red by its sign.
private struct PortfolioPerformanceLabel: View {
    let performance: HoldingPerformance
    let basis: String
    let unit: String

    var body: some View {
        let selected = performance.selected(basis: basis, unit: unit)
        Text(selected.text)
            .font(.caption.bold())
            .foregroundStyle(selected.cents < 0 ? .red : (selected.cents > 0 ? .green : .secondary))
    }
}

/// The depot value with its total gain.
struct PortfolioValueHeader: View {
    let content: PortfolioSnapshot
    let basis: String
    let unit: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(Strings.General.portfolioValue)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(Money.string(cents: content.marketValueCents))
                .font(.title2.bold())
                .rollingNumber(content.marketValueCents)
            PortfolioPerformanceLabel(performance: content.totals, basis: basis, unit: unit)
            if content.usesScenario {
                Label(Strings.Finance.scenarioWithHistoricEtfReturn, systemImage: "chart.line.uptrend.xyaxis")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// Name, shares, price, value, and gain of one position.
struct PortfolioRowContent: View {
    let row: PortfolioRow
    let basis: String
    let unit: String

    @AppStyle private var style

    var body: some View {
        let kind = SecurityKind.of(row.holding)
        HStack(spacing: 12) {
            kindBadge(kind)
            VStack(alignment: .leading, spacing: 3) {
                Text(row.holding.name).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
                Text("\(row.quantity.formatted()) × \(Money.string(cents: row.shownPriceCents))")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                if let cost = averageCostCents {
                    Text(Strings.Finance.cost(Money.string(cents: cost)))
                        .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 3) {
                Text(Money.string(cents: row.valueCents))
                    .font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(.primary)
                PortfolioPerformanceLabel(performance: row.performance, basis: basis, unit: unit)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// The round type symbol on the left, like a broker's logo spot.
    private func kindBadge(_ kind: SecurityKind) -> some View {
        Image(systemName: kind.symbol)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(style.accent)
            .frame(width: 40, height: 40)
            .background(Circle().fill(style.accent.opacity(0.15)))
            .overlay(Circle().strokeBorder(style.accent.opacity(0.25), lineWidth: 1))
    }

    /// The average price paid per share still held, if a purchase is known.
    private var averageCostCents: Int? {
        let base = row.performance.purchaseBase
        guard base > 0, row.quantity > 0 else { return nil }
        return Int((Double(base) / row.quantity).rounded())
    }
}

/// A plated link row with a title and a chevron.
struct PortfolioCardLink<Title: View>: View {
    let path: Binding<NavigationPath>?
    let route: FinanceRoute
    @ViewBuilder let title: Title

    var body: some View {
        Group {
            if let path {
                Button {
                    path.wrappedValue.append(route)
                } label: {
                    label
                }
            } else {
                NavigationLink(value: route) {
                    label
                }
            }
        }
        .buttonStyle(.bouncy)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appActionTile(radius: 14)
    }

    /// The title with its chevron.
    private var label: some View {
        LinkTileLabel { title }
    }
}

/// The depot's analysis screens, on the page behind "More" in the list and the card layout, so
/// only the savings plans stay on the first level.
enum DepotTool: CaseIterable, Identifiable {
    case shares, rebalancing, fundCosts, benchmark

    var id: Self { self }

    /// The screen the tool opens.
    var route: FinanceRoute {
        switch self {
        case .shares: .portfolioShares
        case .rebalancing: .rebalancing
        case .fundCosts: .fundCosts
        case .benchmark: .benchmark
        }
    }

    /// The tool's label; rebalancing and costs show a short status beside it.
    @MainActor @ViewBuilder
    func label(holdings: [PortfolioHolding]) -> some View {
        switch self {
        case .shares: PortfolioLinkLabel.shares
        case .rebalancing: RebalancingLinkLabel(holdings: holdings)
        case .fundCosts: FundCostLinkLabel(holdings: holdings)
        case .benchmark: PortfolioLinkLabel.benchmark
        }
    }

    /// The title of the link to the tools page.
    static var moreLabel: some View {
        Label(Strings.General.more, systemImage: "ellipsis.circle")
    }
}

/// The labels of the depot's links, with a symbol each, shared by the list and the card layout.
enum PortfolioLinkLabel {
    static var savingsPlans: some View {
        Label(Strings.Finance.savingsPlans, systemImage: "arrow.triangle.2.circlepath")
    }

    static var shares: some View {
        Label(Strings.Finance.shares, systemImage: "chart.pie")
    }

    /// The link to the comparison with the MSCI World.
    static var benchmark: some View {
        Label(Strings.Finance.benchmarkMsciWorld, systemImage: "chart.line.uptrend.xyaxis")
    }
}

/// The depot's analysis screens on a page of their own. They look at the whole depot.
struct DepotToolsView: View {
    @Query(sort: \PortfolioHolding.name) private var holdings: [PortfolioHolding]

    var body: some View {
        AppForm {
            Section {
                ForEach(DepotTool.allCases) { tool in
                    NavigationLink(value: tool.route) { tool.label(holdings: holdings) }
                }
            }
            .appGlassRow()
        }
        .navigationTitle(Strings.General.more)
        .navigationBarTitleDisplayMode(.inline)
    }
}
