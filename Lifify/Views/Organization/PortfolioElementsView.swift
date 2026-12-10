import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// The depot section embedded in Finance, optionally limited to one account.
struct PortfolioElementsView: View {
    var accountID: UUID?
    var showsValueHeader = true
    var path: Binding<NavigationPath>? = nil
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
    /// Whether the analysis screens under "More" are shown; collapsed on every visit.
    @State private var showsMoreTools = false

    /// The card that opens and closes the analysis screens.
    private var moreToolsCard: some View {
        Button {
            withAnimation(.snappy) { showsMoreTools.toggle() }
        } label: {
            HStack {
                DepotTool.moreLabel
                    .font(.headline)
                    .foregroundStyle(.primary)
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
                    .rotationEffect(.degrees(showsMoreTools ? 180 : 0))
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appTintedPlate(radius: 14)
    }

    /// The positions of the shown account, or all of them.
    private var scopedHoldings: [PortfolioHolding] {
        holdings.filter { accountID == nil || $0.accountID == accountID }
    }

    /// The day the depot is valued on: today in the running period, else the period's last day.
    private var day: Date {
        filters.projectionDay(entries: entries, forecasts: forecasts, accounts: accounts)
    }

    /// The last day of the selected period, up to which planned savings-plan buys are listed.
    private var listDay: Date {
        filters.forecastListDay(entries: entries, forecasts: forecasts, accounts: accounts)
    }

    /// The calculated depot for the selected period and account.
    private var snapshot: PortfolioSnapshot {
        model.snapshot(holdings: scopedHoldings, through: day, sort: sort)
    }

    /// The savings plans of the shown account.
    private var visiblePlans: [SavingsPlanRecord] {
        savingsPlans.filter { accountID == nil || $0.portfolioAccountID == accountID }
    }

    var body: some View {
        let content = snapshot
        return VStack(alignment: .leading, spacing: 8) {
            if showsValueHeader {
                PortfolioValueHeader(content: content, basis: basis, unit: unit)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .appTintedPlate(radius: 14)
            }
            if !visiblePlans.isEmpty {
                PortfolioCardLink(path: path, route: .savingsPlans) {
                    PortfolioLinkLabel.savingsPlans
                }
            }
            if !content.rows.isEmpty {
                moreToolsCard
                if showsMoreTools {
                    // The tools look at the whole depot, not only the shown account.
                    ForEach(DepotTool.allCases) { tool in
                        PortfolioCardLink(path: path, route: tool.route) { tool.label(holdings: holdings) }
                    }
                }
            }
            optionsCard
            actionButtons(content)
            holdingList(content)
        }
        .onAppear {
            HoldingMaintenance.backfillPurchaseDates(content.rows.map(\.holding))
            savingsPlans = SavingsPlanStore.all()
        }
        .sheet(isPresented: $showingNew) { HoldingForm(holding: nil, preferredAccountID: accountID) }
        .sheet(item: $edited) { HoldingForm(holding: $0, preferredAccountID: accountID) }
        .sheet(item: $selected) { HoldingDetailView(holding: $0, day: day, listDay: listDay, holdings: scopedHoldings) }
    }

    /// The period, unit, and sort controls.
    private var optionsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            PortfolioOptionPicker<PortfolioBasis>(title: L("Zeitraum", "Period"), selection: $basis)
            PortfolioOptionPicker<PortfolioUnit>(title: L("Einheit", "Unit"), selection: $unit)
            PortfolioOptionPicker<PortfolioSort>(title: L("Sortierung", "Sort"), selection: $sort)
        }
        .padding(12)
        .appTintedPlate(radius: 14)
    }

    /// The refresh and add buttons.
    private func actionButtons(_ content: PortfolioSnapshot) -> some View {
        HStack(spacing: 16) {
            refreshButton(content)
            Button {
                showingNew = true
            } label: {
                Image(systemName: "plus")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.primary)
                    .frame(width: 52, height: 52)
                    .boundedBubble(circle: true)
            }
            .buttonStyle(.borderless)
            .tint(.primary)
            .accessibilityLabel(L("Position", "Holding"))
        }
    }

    /// Fetches the current prices of the shown positions.
    private func refreshButton(_ content: PortfolioSnapshot) -> some View {
        Button {
            Task {
                isRefreshing = true
                await MarketDataService.refresh(holdings: content.rows.map(\.holding), context: context)
                isRefreshing = false
            }
        } label: {
            Group {
                if isRefreshing {
                    ProgressView()
                } else {
                    Label(L("Kurse aktualisieren", "Refresh quotes"), systemImage: "arrow.clockwise")
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .font(.headline.weight(.semibold))
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .liquidGlassSurface()
        }
        .buttonStyle(.borderless)
        .tint(.primary)
        .disabled(isRefreshing || content.rows.isEmpty)
    }

    /// The positions, or a note when there are none.
    @ViewBuilder
    private func holdingList(_ content: PortfolioSnapshot) -> some View {
        if content.rows.isEmpty {
            Text(L("Keine Depotpositionen", "No holdings"))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .appTintedPlate(radius: 14)
        } else {
            ForEach(content.rows) { holdingRow($0) }
        }
    }

    /// One plated position with its context menu.
    private func holdingRow(_ row: PortfolioRow) -> some View {
        Button {
            selected = row.holding
        } label: {
            PortfolioRowContent(row: row, basis: basis, unit: unit)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .appTintedPlate(radius: 14)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(L("Bearbeiten", "Edit")) { edited = row.holding }
            Button(L("Löschen", "Delete"), role: .destructive) {
                HoldingMaintenance.deletePosition(row.holding, context: context)
            }
        }
    }
}
