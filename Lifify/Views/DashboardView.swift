import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// The finance overview. Its figures come from ``FinanceOverviewData`` and ``FinanceOverviewModel``;
/// the view shows them and keeps what the person opened or typed.
struct DashboardView: View {
    let isMainTab: Bool
    var path: Binding<NavigationPath>?
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]
    @Query private var holdings: [PortfolioHolding]
    @Query private var fixedCosts: [FixedCost]
    @Query private var forecasts: [IncomeForecast]
    @Query private var variableBudgets: [VariableBudget]
    @Query private var splits: [TransactionSplit]
    @Query(sort: \ShoppingItem.createdAt, order: .reverse) private var shopping: [ShoppingItem]
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var filters: FinanceFilterStore
    @State private var model = FinanceOverviewModel()
    @State private var selectedBooking: LedgerEntry?
    @State private var editingBooking: LedgerEntry?
    @State private var newBookingCategory: BookingCategory?
    @State private var bookingQuery = ""
    @State private var editedTransfer: TransferForecastRecord?
    @State private var editedIncomeForecast: IncomeForecast?
    @State private var editedFixedCost: FixedCost?
    @State private var editedBudget: VariableBudget?
    @State private var editedShopping: ShoppingItem?
    @State private var selectedForecast: ForecastListItem?
    @State private var forecastQuery = ""
    @State private var newForecast: NewForecast?
    @State private var savingsForecastsExpanded = false
    @State private var depotReady = false
    @AppStorage(ForecastSkipStore.revisionKey) private var forecastSkipRevision = 0
    @AppStorage(ForecastPeriodLinkStore.revisionKey) private var forecastLinkRevision = 0
    @AppStorage(ForecastMatchRejectionStore.revisionKey) private var forecastRejectionRevision = 0
    @AppStorage("portfolioPerformanceBasis") private var portfolioBasis = "today"
    @AppStorage("portfolioPerformanceUnit") private var portfolioUnit = "percent"

    init(isMainTab: Bool = false, path: Binding<NavigationPath>? = nil) {
        self.isMainTab = isMainTab
        self.path = path
    }

    /// The overview's data in the chosen scope, built from the queries and the filters.
    private var overview: FinanceOverviewData {
        FinanceOverviewData(
            accounts: accounts, entries: entries, holdings: holdings, fixedCosts: fixedCosts,
            forecasts: forecasts, variableBudgets: variableBudgets, splits: splits,
            shopping: shopping, filters: filters
        )
    }

    var body: some View {
        let overview = overview
        Group {
            if let period = overview.selectedPeriod {
                periodPage(period, overview: overview)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ContentUnavailableView(
                        L("Noch kein Zeitraum", "No period yet"),
                        systemImage: "calendar",
                        description: Text(L(
                            "Lege ein Konto und eine Haupteinnahme an.",
                            "Create an account and a primary income."
                        ))
                    )
                    if isMainTab && !filters.showsDepot { FinanceMoreSection(path: path) }
                }
                .padding(12)
            }
        }
        .appGlassCanvas()
        .toolbar(isMainTab ? .hidden : .automatic, for: .navigationBar)
        .navigationTitle(isMainTab ? "" : L("Finanzen", "Finance"))
        .navigationBarTitleDisplayMode(.inline)
        .modifier(FinanceDestinationRegistration(isEnabled: path == nil))
        .modifier(DashboardSheets(view: self, period: overview.selectedPeriod, account: overview.account))
    }

    /// The filters and, once ready, the list of the selected period; it prepares the depot or the summary.
    private func periodPage(_ period: ForecastPeriod, overview: FinanceOverviewData) -> some View {
        VStack(spacing: 0) {
            FinanceFilterControls(periods: overview.periods, accounts: overview.filterAccounts)
                .padding(.horizontal, 12)
                .padding(.top, 8)
                .padding(.bottom, 4)
            if isPageReady(overview) {
                periodList(period, overview: overview)
            } else {
                pageLoading
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: filters.showsDepot) { await prepareDepot() }
        .task(id: overview.forecastToken(skipRevision: forecastSkipRevision, linkRevision: forecastLinkRevision)) {
            guard !filters.showsDepot else { return }
            await Task.yield()
            try? await Task.sleep(for: .milliseconds(32))
            guard !Task.isCancelled else { return }
            await model.refresh(self.overview, current: { self.overview.selectionToken }, context: context)
        }
    }

    /// Shows a short spinner the first time the depot opens, then books due savings plans.
    private func prepareDepot() async {
        guard filters.showsDepot else {
            depotReady = false
            return
        }
        if DepotLoad.shouldSpin(ready: depotReady, opened: true) {
            await Task.yield()
            try? await Task.sleep(for: .milliseconds(32))
            guard !Task.isCancelled else { return }
            depotReady = true
        }
        SavingsPlanRunner.bookDue(context: context)
        SavingsPlanFixedCosts.sync(context: context)
    }

    /// The summary or depot, the forecasts of a running period, and the bookings.
    private func periodList(_ period: ForecastPeriod, overview: FinanceOverviewData) -> some View {
        List {
            Section {
                if filters.showsDepot {
                    depotContent(period, overview: overview)
                } else if let summary = model.summary {
                    financeSummary(summary, period: period, overview: overview)
                }
            }
            .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 4, trailing: 12))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            // A finished period has no forecasts left, so its section would always be empty.
            if !filters.showsDepot && !period.isPast() {
                forecastSection(period, overview: overview)
            }
            bookingSection(overview)
        }
        .listStyle(.plain)
        .listRowSpacing(0)
        .scrollContentBackground(.hidden)
        .appAccentTint()
        .listSectionSpacing(FinanceMoreDirectory.sectionSpacing)
    }

    /// The forecasts of the period with their search.
    private func forecastSection(_ period: ForecastPeriod, overview: FinanceOverviewData) -> some View {
        Section {
            FinanceSearchRow(prompt: L("Prognose suchen", "Search forecasts"), query: $forecastQuery, addLabel: L("Prognose hinzufügen", "Add forecast")) {
                ForEach(NewForecast.allCases) { kind in
                    Button(kind.label) { newForecast = kind }
                }
            }
            let _ = forecastRejectionRevision
            let lines = overview.forecastLines(period, query: forecastQuery, expanded: savingsForecastsExpanded)
            if lines.isEmpty {
                Text(forecastQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? L("In diesem Zeitraum liegen keine Prognosen.", "There are no forecasts in this period.")
                    : L("Keine Prognose gefunden.", "No forecast found."))
                    .foregroundStyle(.secondary)
                    .appJoinedCard(.single)
            }
            ForEach(Array(lines.enumerated()), id: \.element.id) { index, line in
                forecastLine(line, scope: overview.bookingScope)
                    .appJoinedCard(ListCardEdge.edge(index: index, count: lines.count))
            }
        } header: {
            sectionHeader(L("Prognosen", "Forecasts"))
        }
    }

    /// The bookings of the period with their search.
    private func bookingSection(_ overview: FinanceOverviewData) -> some View {
        Section {
            FinanceSearchRow(prompt: L("Buchung suchen", "Search transactions"), query: $bookingQuery, addLabel: L("Buchung hinzufügen", "Add transaction")) {
                ForEach(BookingCategory.manualChoices) { category in
                    Button(category.label) { newBookingCategory = category }
                }
            }
            let rows = overview.bookings(matching: bookingQuery)
            if rows.isEmpty {
                Text(bookingQuery.isEmpty
                    ? L("In diesem Zeitraum liegen keine Buchungen.", "There are no transactions in this period.")
                    : L("Keine Buchung gefunden.", "No transaction found."))
                    .foregroundStyle(.secondary)
                    .appJoinedCard(.single)
            }
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, entry in
                bookingRow(entry, overview: overview)
                    .appJoinedCard(ListCardEdge.edge(index: index, count: rows.count))
            }
        } header: {
            sectionHeader(L("Buchungen", "Transactions"))
        }
    }

    /// A list section's title.
    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.title3.weight(.semibold))
            .foregroundStyle(.primary)
            .textCase(nil)
    }

    /// One booking: tapping shows it, swiping edits or deletes it.
    private func bookingRow(_ entry: LedgerEntry, overview: FinanceOverviewData) -> some View {
        Button {
            selectedBooking = entry
        } label: {
            TransactionRow(
                entry: entry,
                accounts: accounts,
                holdings: holdings,
                ledgerEntries: entries,
                viewedAccountID: filters.showsDepot ? nil : overview.account?.id,
                scope: overview.bookingScope
            )
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                BookingList.delete(entry, splits: splits, context: context)
            } label: {
                Label(L("Löschen", "Delete"), systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button {
                editingBooking = entry
            } label: {
                Label(L("Bearbeiten", "Edit"), systemImage: "pencil")
            }
            .appAccentTint()
        }
    }

    /// The period's figures.
    @ViewBuilder
    private func financeSummary(_ summary: FinanceOverviewSummary, period: ForecastPeriod, overview: FinanceOverviewData) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            netWorthCard(summary.forecast, period: period, overview: overview)
            if filters.showsDepot {
                PortfolioElementsView(accountID: nil, showsValueHeader: false, path: path)
            } else {
                summaryTiles(summary, period: period, overview: overview)
            }
            if isMainTab && !filters.showsDepot { FinanceMoreSection(path: path) }
        }
    }

    /// Income, expenses, and difference; opening and closing balance; fixed and variable costs; shopping.
    @ViewBuilder
    private func summaryTiles(_ summary: FinanceOverviewSummary, period: ForecastPeriod, overview: FinanceOverviewData) -> some View {
        let snapshot = summary.forecast
        let prognose = snapshot.bookedIncome + snapshot.openIncome - snapshot.bookedExpenses - snapshot.openExpenses
        let future = overview.isFuturePeriod(period)
        let showNotes = overview.showsForecastNotes(period)
        EqualHeightTileRow {
            linked(.income) {
                flowTile(L("Einnahmen", "Income"), amount: snapshot.income,
                         note: showNotes ? FlowNote(title: L("Offen", "Open"), cents: snapshot.openIncome) : nil, fillsRow: true)
            }
            linked(.expenses) {
                flowTile(L("Ausgaben", "Expenses"),
                         amount: future ? -(snapshot.bookedExpenses + snapshot.openExpenses) : -snapshot.bookedExpenses,
                         note: showNotes ? FlowNote(title: L("Offen", "Open"), cents: -snapshot.openExpenses) : nil, fillsRow: true)
            }
            flowTile(L("Differenz", "Difference"), amount: future ? prognose : snapshot.realDifference,
                     note: showNotes ? FlowNote(title: L("Prognose", "Forecast"), cents: prognose) : nil, fillsRow: true)
        }
        EqualHeightTileRow {
            balanceTile(L("Startsaldo", "Opening balance"), amount: snapshot.startBalance, liquid: summary.liquidStart)
            // A finished period's closing balance is what was booked, not a forecast.
            balanceTile(
                period.isPast() ? L("Endsaldo", "Closing balance") : L("Endsaldo (Prognose)", "Closing balance (forecast)"),
                amount: snapshot.startBalance + prognose,
                liquid: summary.liquidEnd
            )
        }
        EqualHeightTileRow {
            linked(.fixedCosts) {
                flowTile(L("Fixkosten", "Fixed costs"),
                         amount: future ? -(snapshot.bookedFixed + snapshot.remainingFixed) : -snapshot.bookedFixed,
                         note: showNotes ? FlowNote(title: L("Offen", "Open"), cents: -snapshot.remainingFixed) : nil, fillsRow: true)
            }
            linked(.variableCosts) {
                flowTile(L("Variable Kosten", "Variable costs"),
                         amount: future ? -(snapshot.bookedVariable + snapshot.remainingVariable) : -snapshot.bookedVariable,
                         note: showNotes ? FlowNote(title: L("Offen", "Open"), cents: -snapshot.remainingVariable) : nil, fillsRow: true)
            }
        }
        linked(.shopping) { biasCard(snapshot, showsPlanned: !period.isPast()) }
    }

    /// The depot view of the overview.
    private func depotContent(_ period: ForecastPeriod, overview: FinanceOverviewData) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            let change = overview.portfolioChange(basis: portfolioBasis, unit: portfolioUnit)
            NetWorthHeader(
                cents: HoldingMaintenance.marketValue(of: holdings, through: period.depotValuationDay()),
                caption: change.text, captionColor: Self.gainColor(change.cents), boldCaption: true
            )
            .financeCard()
            PortfolioElementsView(accountID: nil, showsValueHeader: false, path: path)
        }
    }

    /// Red for a loss, green for a gain, gray for none.
    private static func gainColor(_ cents: Int) -> Color {
        cents < 0 ? .red : (cents > 0 ? .green : .secondary)
    }

    /// One forecast line or the savings group.
    @ViewBuilder
    private func forecastLine(_ line: ForecastDisplayLine, scope: BookingScope) -> some View {
        if line.isSavingsHeader {
            savingsForecastHeader(bookedCents: line.bookedCents, openCents: line.openCents)
        } else if let item = line.item {
            forecastButton(item, scope: scope)
        }
    }

    /// A forecast with its actions.
    private func forecastButton(_ item: ForecastListItem, scope: BookingScope) -> some View {
        Button {
            selectedForecast = item
        } label: {
            ForecastRow(item: item, scope: scope)
        }
        .buttonStyle(.plain)
        .opacity(item.settled ? 0.45 : 1)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                ForecastSkipStore.skip(item.refKind, id: item.sourceID, on: item.date)
            } label: {
                Label(L("Löschen", "Delete"), systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button {
                editForecast(item)
            } label: {
                Label(L("Bearbeiten", "Edit"), systemImage: "pencil")
            }
            .appAccentTint()
        }
    }

    /// The savings group header.
    private func savingsForecastHeader(bookedCents: Int, openCents: Int) -> some View {
        let expanded = savingsForecastsExpanded || !forecastQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let total = bookedCents + openCents
        return Button {
            savingsForecastsExpanded.toggle()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: BookingCategory.savingsPlan.systemImage)
                    .frame(width: 28)
                    .foregroundStyle(.primary)
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("Sparpläne", "Savings plans"))
                        .foregroundStyle(.primary)
                    Text("\(L("Gesamt", "Total")) \(Money.string(cents: total))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(L("Gebucht", "Booked")) \(Money.string(cents: bookedCents)) · \(L("Offen", "Open")) \(Money.string(cents: openCents))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
    }

    /// Opens the editor of a forecast.
    private func editForecast(_ item: ForecastListItem) {
        switch item.kind {
        case .income(let forecast):
            editedIncomeForecast = forecast
        case .expense(let id):
            editedFixedCost = fixedCosts.first { $0.id == id }
        case .transfer(let forecast):
            editedTransfer = forecast
        case .variable(let id):
            editedBudget = variableBudgets.first { $0.id == id }
        case .shopping(let id):
            editedShopping = shopping.first { $0.id == id }
        }
    }

    /// Says whether the depot or the summary of the current selection is ready to show.
    private func isPageReady(_ overview: FinanceOverviewData) -> Bool {
        if filters.showsDepot {
            return !DepotLoad.shouldSpin(ready: depotReady, opened: true)
        }
        return model.isReady(for: overview)
    }

    /// The loader shown while the page is prepared.
    private var pageLoading: some View {
        VStack {
            Spacer(minLength: 48)
            LififyLoader()
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
            Spacer(minLength: 48)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }


    /// A link that works with or without a navigation path.
    private func linked<Label: View>(_ route: FinanceRoute, @ViewBuilder label: () -> Label) -> some View {
        Group {
            if let path {
                Button {
                    path.wrappedValue.append(route)
                } label: {
                    label()
                }
            } else {
                NavigationLink(value: route, label: label)
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .top)
    }

    /// The net worth card: the depot's gain when the depot is shown, otherwise the date of the value.
    private func netWorthCard(_ forecast: PeriodForecast, period: ForecastPeriod, overview: FinanceOverviewData) -> some View {
        Group {
            if filters.showsDepot {
                let change = overview.portfolioChange(basis: portfolioBasis, unit: portfolioUnit)
                NetWorthHeader(cents: forecast.netWorth, caption: change.text, captionColor: Self.gainColor(change.cents), boldCaption: true)
            } else {
                NetWorthHeader(cents: forecast.netWorth, caption: overview.netWorthCaption(period), captionColor: .secondary, boldCaption: false)
            }
        }
        .financeCard()
    }

    /// The shopping list tile: what was applied, and what is still planned. A finished period
    /// shows only the applied amount, since nothing can still be planned in it.
    private func biasCard(_ forecast: PeriodForecast, showsPlanned: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(FinanceTileCopy.shopping)
                .font(.headline)
                .foregroundStyle(.secondary)
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(FinanceTileCopy.applied)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(Money.string(cents: forecast.biasApplied))
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.red)
                }
                Spacer()
                if showsPlanned {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(FinanceTileCopy.planned)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(Money.string(cents: forecast.biasPlanned))
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.primary)
                    }
                }
            }
        }
        .financeCard(padding: 12)
    }

    /// An income or expense tile.
    private func flowTile(_ title: String, amount: Int, note: FlowNote? = nil, fillsRow: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Text(Money.signed(cents: amount))
                .font(.title3.weight(.semibold))
                .foregroundStyle(flowColor(amount))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            if let note {
                Text(note.title)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
                Text(Money.signed(cents: note.cents))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(flowColor(note.cents))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
            }
        }
        .financeCard(padding: 12, fillsRow: fillsRow)
    }

    /// A balance tile.
    private func balanceTile(
        _ title: String,
        amount: Int,
        liquid: Int? = nil
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Text(Money.string(cents: amount))
                .font(.title3.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.55)
            if let liquid {
                Text(L("Liquide", "Liquid"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(Money.string(cents: liquid))
                    .font(.title3.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
            }
        }
        .financeCard(padding: 12, fillsRow: true)
    }

    /// Returns the color of a flow.
    private func flowColor(_ cents: Int) -> Color {
        if cents > 0 { return .green }
        if cents < 0 { return .red }
        return .primary
    }

    /// The kinds of forecast the plus menu creates.
    enum NewForecast: String, CaseIterable, Identifiable {
        case income, transfer, savingsPlan, fixedCost, budget

        var id: String { rawValue }

        /// The menu text.
        var label: String {
            switch self {
            case .income: L("Einnahmeprognose", "Income forecast")
            case .transfer: L("Umbuchungsprognose", "Transfer forecast")
            case .savingsPlan: L("Sparplan", "Savings plan")
            case .fixedCost: L("Fixkosten", "Fixed cost")
            case .budget: L("Variable Kosten", "Variable cost")
            }
        }
    }

    /// The sheets of the overview: booking forms and details, forecast editors and details, and new forecasts.
    private struct DashboardSheets: ViewModifier {
        let view: DashboardView
        let period: ForecastPeriod?
        let account: Account?

        func body(content: Content) -> some View {
            content
                .sheet(item: view.$editingBooking) { TransactionFormView(entry: $0, splits: view.splits) }
                .sheet(item: view.$newBookingCategory) { TransactionFormView(entry: nil, splits: view.splits, lockedCategory: $0) }
                .sheet(item: view.$selectedBooking) { TransactionDetailView(entry: $0) }
                .sheet(item: view.$editedTransfer) { TransferForecastForm(forecast: $0) }
                .sheet(item: view.$editedIncomeForecast) { IncomeForecastForm(forecast: $0) }
                .sheet(item: view.$editedFixedCost) { FixedCostForm(cost: $0) }
                .sheet(item: view.$editedBudget) { VariableBudgetForm(budget: $0) }
                .sheet(item: view.$editedShopping) { ShoppingItemForm(item: $0) }
                .sheet(item: view.$selectedForecast) { item in
                    if let period {
                        ForecastDetailView(item: item, period: period, account: account)
                    }
                }
                .sheet(item: view.$newForecast) { kind in
                    switch kind {
                    case .income: IncomeForecastForm(forecast: nil)
                    case .transfer: TransferForecastForm(forecast: nil)
                    case .savingsPlan: SavingsPlanCreateForm()
                    case .fixedCost: FixedCostForm(cost: nil)
                    case .budget: VariableBudgetForm(budget: nil)
                    }
                }
        }
    }
}

/// The search field of an overview list with its plus menu.
private struct FinanceSearchRow<MenuContent: View>: View {
    let prompt: String
    @Binding var query: String
    let addLabel: String
    @ViewBuilder let menu: MenuContent

    var body: some View {
        HStack(spacing: 16) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField(prompt, text: $query)
                    .textFieldStyle(.plain)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 52)
            .appTintedCapsule()
            .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08)))
            .clipShape(Capsule())
            Menu {
                menu
            } label: {
                Image(systemName: "plus")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.primary)
                    .frame(width: 52, height: 52)
                    .boundedBubble(circle: true)
            }
            .buttonStyle(.borderless)
            .tint(.primary)
            .accessibilityLabel(addLabel)
        }
        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 10, trailing: 16))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }
}

/// The large net worth figure with its caption.
private struct NetWorthHeader: View {
    let cents: Int
    let caption: String
    let captionColor: Color
    let boldCaption: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(L("Gesamtvermögen", "Net worth"))
                .font(.headline)
                .foregroundStyle(.secondary)
            Text(Money.string(cents: cents))
                .font(.largeTitle.bold())
                .lineLimit(1)
            Text(caption)
                .font(boldCaption ? .subheadline.bold() : .subheadline)
                .foregroundStyle(captionColor)
        }
    }
}

/// One forecast row: symbol, title, kind, date, state, and the signed amount.
private struct ForecastRow: View {
    let item: ForecastListItem
    let scope: BookingScope

    var body: some View {
        let category = self.category
        let paint = BookingClassification.paint(category: category, signed: item.signedCents, scope: scope)
        HStack(spacing: 12) {
            Image(systemName: symbol(category))
                .frame(width: 28)
                .foregroundStyle(category == .income || category == .expense ? Color.primary : paint.iconColor)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                Text("\(caption) · \(AppDate.numeric(item.date)) · \(item.settled ? L("Gebucht", "Booked") : L("Prognose", "Forecast"))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(Money.signed(cents: item.signedCents))
                .foregroundStyle(amountColor(category, paint: paint))
                .monospacedDigit()
        }
    }

    /// Says whether the forecast is a savings plan.
    private var isSavings: Bool {
        item.fixedCostID != nil && SavingsPlanFixedCosts.isManagedName(item.title)
    }

    /// The booking category the forecast looks like.
    private var category: BookingCategory {
        switch item.kind {
        case .income: .income
        case .expense: isSavings ? .savingsPlan : .expense
        case .transfer: .transfer
        case .variable, .shopping: .expense
        }
    }

    /// The kind of forecast in words.
    private var caption: String {
        switch item.kind {
        case .income: L("Einnahme", "Income")
        case .expense: isSavings ? L("Sparplan", "Savings plan") : L("Fixkosten", "Fixed cost")
        case .transfer: L("Umbuchung", "Transfer")
        case .variable: L("Variable Kosten", "Variable cost")
        case .shopping: L("Einkaufszettel", "Shopping list")
        }
    }

    /// The row's symbol.
    private func symbol(_ category: BookingCategory) -> String {
        switch item.kind {
        case .variable: "gauge.with.dots.needle.67percent"
        case .shopping: "cart"
        default: category.systemImage
        }
    }

    /// Income is green and expenses red; other kinds use their booking color.
    private func amountColor(_ category: BookingCategory, paint: BookingPaint) -> Color {
        switch category {
        case .income: .green
        case .expense: .red
        default: paint.amountColor
        }
    }
}

/// Registers the finance routes when no path is used.
private struct FinanceDestinationRegistration: ViewModifier {
    let isEnabled: Bool

    func body(content: Content) -> some View {
        if isEnabled {
            content.navigationDestination(for: FinanceRoute.self) { FinanceRouteScreen(route: $0) }
        } else {
            content
        }
    }
}

/// The links to further finance areas.
private struct FinanceMoreSection: View {
    var path: Binding<NavigationPath>?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(FinanceMoreDirectory.title)
                .font(FinanceMoreDirectory.font(FinanceMoreDirectory.sectionFontName))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(FinanceMoreDirectory.rows.enumerated()), id: \.element.id) { index, link in
                    if index > 0 {
                        Divider().padding(.leading, 48)
                    }
                    sectionLink(link)
                }
            }
            .appTintedPlate(radius: 14)
        }
    }

    /// One link section.
    private func sectionLink(_ link: FinanceMoreLink) -> some View {
        Group {
            if let path {
                Button {
                    path.wrappedValue.append(link.route)
                } label: {
                    row(link)
                }
            } else {
                NavigationLink(value: link.route) {
                    row(link)
                }
            }
        }
        .buttonStyle(.plain)
    }

    /// One link row.
    private func row(_ link: FinanceMoreLink) -> some View {
        HStack(spacing: 12) {
            Image(systemName: link.symbol)
                .frame(width: 32)
                .foregroundStyle(.secondary)
            Text(link.title)
                .font(FinanceMoreDirectory.font(FinanceMoreDirectory.rowFontName))
                .foregroundStyle(.primary)
            Spacer()
            Image(systemName: "chevron.right")
                .font(FinanceMoreDirectory.font(FinanceMoreDirectory.chevronFontName))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, FinanceMoreDirectory.rowHorizontalPadding)
        .padding(.vertical, FinanceMoreDirectory.rowVerticalPadding)
        .contentShape(Rectangle())
    }
}

/// Reports a tile's height.
private struct TileHeightPreference: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// Carries a row's tile height.
private struct TileRowHeightKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

/// Access to the tile height.
private extension EnvironmentValues {
    var tileRowHeight: CGFloat {
        get { self[TileRowHeightKey.self] }
        set { self[TileRowHeightKey.self] = newValue }
    }
}

/// Makes the tiles of a row equally high.
private struct EqualHeightTileRow<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @State private var height: CGFloat = 0

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            content()
        }
        .environment(\.tileRowHeight, height)
        .onPreferenceChange(TileHeightPreference.self) { height = $0 }
    }
}

/// A small note on a tile.
private struct FlowNote {
    var title: String
    var cents: Int
}

/// The finance card style.
private struct FinanceCardModifier: ViewModifier {
    var padding: CGFloat
    var fillsRow: Bool
    @Environment(\.tileRowHeight) private var rowHeight
    @Environment(\.colorScheme) private var scheme
    @AppStorage(AppPalette.storageKey) private var paletteRaw = AppPalette.green.rawValue

    func body(content: Content) -> some View {
        let palette = AppPalette.resolved(paletteRaw)
        let appearance = AppAppearance(scheme)
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background {
                if fillsRow {
                    GeometryReader { geo in
                        Color.clear.preference(key: TileHeightPreference.self, value: geo.size.height)
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: fillsRow && rowHeight > 0 ? rowHeight : 0, alignment: .topLeading)
            .background(AppLook.cardFill(appearance, palette: palette).color(), in: shape)
            .overlay(shape.strokeBorder(AppLook.cardStroke(appearance, palette: palette).color(), lineWidth: 1))
    }
}

/// Finance card helper.
private extension View {
    /// Applies the finance card.
    func financeCard(padding: CGFloat = 12, fillsRow: Bool = false) -> some View {
        modifier(FinanceCardModifier(padding: padding, fillsRow: fillsRow))
    }
}
