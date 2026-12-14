import Foundation
import LififyCore
import Observation
import SwiftData

/// The data of the finance overview and the chosen scope: the stored records the screen shows,
/// the selected account, and whether the depot is shown.
///
/// The view fills it from its queries and filters; every figure the overview shows is calculated here.
@MainActor
public struct FinanceOverviewData {
    public let accounts: [Account]
    public let entries: [LedgerEntry]
    public let holdings: [PortfolioHolding]
    public let fixedCosts: [FixedCost]
    public let forecasts: [IncomeForecast]
    public let variableBudgets: [VariableBudget]
    public let splits: [TransactionSplit]
    public let shopping: [ShoppingItem]
    /// The account chosen in the filter, or `nil` for all accounts.
    public let account: Account?
    /// Whether the depot is shown instead of the cash accounts.
    public let showsDepot: Bool
    /// The salary or calendar periods of the data.
    public let periods: [ForecastPeriod]

    /// Collects the overview's data; the periods are built once from it.
    public init(
        accounts: [Account], entries: [LedgerEntry], holdings: [PortfolioHolding], fixedCosts: [FixedCost],
        forecasts: [IncomeForecast], variableBudgets: [VariableBudget], splits: [TransactionSplit],
        shopping: [ShoppingItem], filters: FinanceFilterStore
    ) {
        self.accounts = accounts
        self.entries = entries
        self.holdings = holdings
        self.fixedCosts = fixedCosts
        self.forecasts = forecasts
        self.variableBudgets = variableBudgets
        self.splits = splits
        self.shopping = shopping
        self.showsDepot = filters.showsDepot
        self.periods = FinancePeriods.all(entries: entries, forecasts: forecasts, accounts: accounts)
        self.account = filters.account(in: accounts.filter { $0.kind != .savingsGroup })
        self.selectedPeriod = filters.period(in: periods)
    }

    /// The period chosen in the filter.
    public let selectedPeriod: ForecastPeriod?

    /// The accounts the filter offers: all but savings groups.
    public var filterAccounts: [Account] {
        accounts.filter { $0.kind != .savingsGroup }
    }

    /// The selected account, or all accounts.
    var scopedAccounts: [Account] {
        if let account { return [account] }
        return accounts
    }

    /// The bookings that touch the selected account, or all bookings.
    var scopedEntries: [LedgerEntry] {
        guard let account else { return entries }
        return entries.filter { entry in
            entry.accountID == account.id || entry.fromAccountID == account.id || entry.toAccountID == account.id
        }
    }

    /// The positions of the selected account, or all positions.
    var scopedHoldings: [PortfolioHolding] {
        guard let account else { return holdings }
        return holdings.filter { $0.accountID == account.id }
    }

    /// Household plans (shopping, household fixed costs) count for all accounts and the main account.
    var includePlans: Bool {
        account == nil || account?.isMain == true
    }

    /// The fixed costs that apply to the scope.
    var forecastFixedCosts: [FixedCost] {
        FixedCostScope.applicable(costs: fixedCosts, account: account, showsDepot: showsDepot, includeHousehold: includePlans)
    }

    /// Which bookings the scope colors as its own: depot, one account, or all.
    public var bookingScope: BookingScope {
        if showsDepot { return .depot }
        if account != nil { return .account }
        return .combined
    }

    /// The cash accounts: all but depots and savings groups.
    var cashAccountIDs: [UUID] {
        accounts.filter { $0.kind != .portfolio && $0.kind != .savingsGroup }.map(\.id)
    }

    /// The income forecasts of the scope; the depot has none.
    var accountScopedForecasts: [IncomeForecast] {
        guard !showsDepot else { return [] }
        guard let account else { return forecasts }
        return forecasts.filter { $0.accountID == account.id }
    }

    /// The gain of the scope's positions at the end of the selected period, in the chosen basis and unit.
    public func portfolioChange(basis: String, unit: String) -> (text: String, cents: Int) {
        Self.portfolioChange(of: scopedHoldings, in: selectedPeriod, basis: basis, unit: unit)
    }

    /// The gain of positions in a period. The running period is valued today, like the figure above
    /// it: its end lies ahead, and a future day only adds forecast growth, which is zero without
    /// the return scenario, so "today" showed 0 % before.
    ///
    /// - Parameters:
    ///   - positions: The positions in scope.
    ///   - period: The selected period; nil means today.
    ///   - basis: The raw value of a ``PortfolioBasis``.
    ///   - unit: The raw value of a ``PortfolioUnit``.
    /// - Returns: The text and the signed cents.
    public static func portfolioChange(
        of positions: [PortfolioHolding], in period: ForecastPeriod?, basis: String, unit: String
    ) -> (text: String, cents: Int) {
        let day = period?.depotValuationDay() ?? FinanceClock.now
        let total = positions.reduce(HoldingPerformance()) { $0.adding(projectedPerformance($1, through: day, holdings: positions)) }
        return total.selected(basis: basis, unit: unit)
    }

    /// The bookings of the selected period and scope that match a search; none without a period.
    public func bookings(matching query: String) -> [LedgerEntry] {
        guard let period = selectedPeriod else { return [] }
        return BookingList.filter(
            entries, period: period, account: account, accounts: accounts, showsDepot: showsDepot,
            query: query.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    /// A period that has not started yet folds planned amounts into the main figure.
    public func isFuturePeriod(_ period: ForecastPeriod) -> Bool {
        let calendar = Calendar.current
        return calendar.startOfDay(for: period.start) > calendar.startOfDay(for: .now)
    }

    /// Says whether open amounts are noted: only in the running period.
    public func showsForecastNotes(_ period: ForecastPeriod) -> Bool {
        !isFuturePeriod(period) && period.end >= Calendar.current.startOfDay(for: .now)
    }

    /// Names the date of the net worth.
    public func netWorthCaption(_ period: ForecastPeriod) -> String {
        let today = Calendar.current.startOfDay(for: .now)
        if period.contains(today) { return L("Heute", "Today") }
        if period.end < today { return L("Zum Periodenende", "At period end") }
        if ReturnScenario.applies(on: period.end), holdings.contains(where: ReturnScenario.isETF) {
            return L("Szenario zum Periodenende", "Scenario at period end")
        }
        return L("Prognose zum Periodenende", "Forecast at period end")
    }

    /// Identifies the chosen scope and period, so a summary is shown only for the selection it was made for.
    public var selectionToken: Int {
        var hasher = Hasher()
        hasher.combine(showsDepot)
        hasher.combine(account?.id)
        hasher.combine(selectedPeriod?.id)
        return hasher.finalize()
    }

    /// Changes whenever a value the summary is calculated from changes.
    ///
    /// - Parameters:
    ///   - skipRevision: The revision of skipped forecasts.
    ///   - linkRevision: The revision of forecasts linked to a period.
    /// - Returns: A hash of the selection, the stores, and the records.
    public func forecastToken(skipRevision: Int, linkRevision: Int) -> Int {
        var hasher = Hasher()
        hasher.combine(selectionToken)
        hasher.combine(skipRevision)
        hasher.combine(linkRevision)
        mixStores(into: &hasher)
        FinanceRenderToken.mix(accounts, into: &hasher)
        FinanceRenderToken.mix(fixedCosts, into: &hasher)
        FinanceRenderToken.mix(forecasts, into: &hasher)
        FinanceRenderToken.mix(variableBudgets, into: &hasher)
        FinanceRenderToken.mix(shopping, into: &hasher)
        FinanceRenderToken.mix(splits, into: &hasher)
        FinanceRenderToken.mix(entries: entries, into: &hasher)
        FinanceRenderToken.mix(holdings: holdings, into: &hasher)
        return hasher.finalize()
    }

    /// Mixes the revisions of the side stores and settings the forecast reads.
    private func mixStores(into hasher: inout Hasher) {
        hasher.combine(IncomeAssignmentStore.fingerprint())
        hasher.combine(ForecastSkipStore.fingerprint())
        hasher.combine(ForecastPeriodLinkStore.fingerprint())
        hasher.combine(ForecastMatchRejectionStore.fingerprint())
        hasher.combine(RefundLinkStore.fingerprint())
        hasher.combine(TransferForecastAssignmentStore.fingerprint())
        hasher.combine(VariableBudgetAccounts.fingerprint())
        hasher.combine(SavingsPlanStore.cacheRevision)
        hasher.combine(HoldingLotStore.cacheRevision)
        hasher.combine(HistoricalPriceStore.cacheRevision)
        hasher.combine(ReturnScenario.revision)
        hasher.combine(DividendReportBuilder.countsAsIncome)
        hasher.combine(CashInterest.isEnabled)
        hasher.combine(CashInterest.annualPercent)
        hasher.combine(TransferForecastStore.all().count)
    }
}

/// The figures of the overview's summary, calculated outside the render.
public struct FinanceOverviewSummary {
    /// The period's forecast for the scope.
    public var forecast: PeriodForecast
    /// The liquid opening balance, shown only for all accounts.
    public var liquidStart: Int?
    /// The liquid closing balance, shown only for all accounts.
    public var liquidEnd: Int?
}

/// The screen model of the finance overview: it keeps the prepared summary and recalculates it
/// outside the render when the data or the selection changes.
@MainActor
@Observable
public final class FinanceOverviewModel {
    /// The last prepared summary.
    public private(set) var summary: FinanceOverviewSummary?
    /// The selection the summary belongs to.
    public private(set) var summarySelection: Int?

    public init() {}

    /// Says whether the summary fits the current selection.
    public func isReady(for data: FinanceOverviewData) -> Bool {
        summary != nil && summarySelection == data.selectionToken
    }

    /// Recalculates the summary; a cancelled task or a changed selection keeps the old one.
    ///
    /// - Parameters:
    ///   - data: The overview's data and scope.
    ///   - current: Reads the selection at the end, so a summary for an old selection is dropped.
    ///   - context: The database context, used to adopt an entered cash balance first.
    public func refresh(_ data: FinanceOverviewData, current: () -> Int, context: ModelContext) async {
        let selection = data.selectionToken
        await Task.yield()
        guard !Task.isCancelled else { return }
        FinanceOverviewPreparation.warmStores(holdings: data.holdings)
        FinanceOverviewPreparation.adoptEnteredCash(accounts: data.accounts, entries: data.entries, context: context)
        await Task.yield()
        guard !Task.isCancelled else { return }
        guard data.selectedPeriod != nil else {
            summary = nil
            summarySelection = nil
            return
        }
        guard let prepared = await data.summary(), !Task.isCancelled, selection == current() else { return }
        summary = prepared
        summarySelection = selection
    }
}

/// Work done before the overview is calculated.
@MainActor
enum FinanceOverviewPreparation {
    /// Loads the stores before the calculation.
    static func warmStores(holdings: [PortfolioHolding]) {
        _ = SavingsPlanStore.all()
        _ = ClosedPositionStore.all()
        if let holding = holdings.first {
            _ = HoldingLotStore.lots(for: holding.id)
            _ = HistoricalPriceStore.cents(for: holding.id, dayKey: Date.now.dayKey)
        }
    }

    /// A leftover today's pin is the entered cash. Fit the first-day opening from it.
    static func adoptEnteredCash(accounts: [Account], entries: [LedgerEntry], context: ModelContext) {
        var ledger = entries
        let adopted = ImportBalance.adoptPinsIfNeeded(accounts: accounts, entries: &ledger, context: context)
        let repaired = ImportBalance.repairOpeningAnchors(accounts: accounts, entries: &ledger, context: context)
        guard !adopted.isEmpty || repaired else { return }
        do {
            try context.save()
            for item in adopted {
                BankImportCursor.mark(item.accountID, currentCents: item.currentCents)
            }
        } catch {
            return
        }
    }
}
