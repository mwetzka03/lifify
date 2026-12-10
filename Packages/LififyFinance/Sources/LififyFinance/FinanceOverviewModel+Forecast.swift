import Foundation
import LififyCore

/// The summary figures of the finance overview: the period forecast of the scope with depot
/// trades, open planned transfers, the combined opening, and the net worth.
extension FinanceOverviewData {
    /// Calculates the summary of the selected period, yielding between the steps so the screen stays responsive.
    ///
    /// - Returns: The summary, or `nil` without a period or when the task was cancelled.
    func summary() async -> FinanceOverviewSummary? {
        guard let period = selectedPeriod else { return nil }
        let raw = await forecast(for: period)
        guard !Task.isCancelled else { return nil }
        await Task.yield()
        guard !Task.isCancelled else { return nil }
        let snapshot = presented(raw, period: period)
        await Task.yield()
        guard !Task.isCancelled else { return nil }
        let liquid = account == nil && !showsDepot ? liquidForecast(for: period) : nil
        return FinanceOverviewSummary(forecast: snapshot, liquidStart: liquid?.startBalance, liquidEnd: liquid?.endBalance)
    }

    /// Calculates the period for the selected scope.
    func forecast(for period: ForecastPeriod) async -> PeriodForecast {
        let combined = account == nil && !showsDepot
        await Task.yield()
        var snapshot = FinanceService.periodForecast(
            period: period,
            periods: periods,
            accounts: scopedAccounts,
            entries: scopedEntries,
            holdings: showsDepot ? holdings : scopedHoldings,
            fixedCosts: forecastFixedCosts,
            variableBudgets: showsDepot ? [] : variableBudgets,
            splits: splits,
            forecasts: accountScopedForecasts,
            shopping: includePlans && !showsDepot ? shopping : [],
            incomePredicate: combined ? { [accounts] in ExternalIncome.countsInCombinedFinance($0, accounts: accounts) } : nil,
            includePortfolioValue: combined,
            countSavingsPlansInCash: true,
            scopedCashAccountIDs: account.map { [$0.id] },
            householdCashAccountIDs: cashAccountIDs
        )
        guard !showsDepot else { return snapshot }
        addTrades(to: &snapshot, period: period)
        if let account {
            let transfer = openTransferTotals(for: account, period: period)
            snapshot.openIncome += transfer.income
            snapshot.income += transfer.income
            snapshot.openExpenses += transfer.expenses
            snapshot.expenses += transfer.expenses
        }
        if combined {
            snapshot.startBalance = await combinedOpening(for: period)
        }
        applyNetWorth(to: &snapshot, period: period)
        return snapshot
    }

    /// Adds the cash that depot trades brought or cost in the period.
    func addTrades(to snapshot: inout PeriodForecast, period: ForecastPeriod) {
        let tradedIncome = PortfolioCashFlow.countedCents(
            kind: .income, entries: scopedEntries, accounts: accounts, holdings: holdings, period: period, account: account
        )
        let tradedExpenses = PortfolioCashFlow.countedCents(
            kind: .expense, entries: scopedEntries, accounts: accounts, holdings: holdings, period: period, account: account
        )
        snapshot.bookedIncome += tradedIncome
        snapshot.bookedExpenses += tradedExpenses
        snapshot.income += tradedIncome
        snapshot.expenses += tradedExpenses
    }

    /// Current period shows the live cash. Past and future show that period's Endsaldo.
    func applyNetWorth(to snapshot: inout PeriodForecast, period: ForecastPeriod) {
        guard !showsDepot else { return }
        let today = Calendar.current.startOfDay(for: .now)
        if period.contains(today) {
            if let account, account.kind != .portfolio {
                snapshot.netWorth = FinanceService.currentBalance(for: account, entries: scopedEntries)
            }
            return
        }
        snapshot.netWorth = snapshot.startBalance
            + snapshot.bookedIncome + snapshot.openIncome
            - snapshot.bookedExpenses - snapshot.openExpenses
    }

    /// All-accounts opening is each account's own opening plus the depot on the day before.
    func combinedOpening(for period: ForecastPeriod) async -> Int {
        var cash = 0
        for cashAccount in accounts where cashAccount.kind != .portfolio && cashAccount.kind != .savingsGroup {
            await Task.yield()
            if Task.isCancelled { return cash }
            cash += opening(of: cashAccount, in: period)
        }
        await Task.yield()
        if Task.isCancelled { return cash }
        let start = Calendar.current.startOfDay(for: period.start)
        let dayBefore = Calendar.current.date(byAdding: .day, value: -1, to: start) ?? start
        return cash + HoldingMaintenance.marketValue(of: holdings, through: dayBefore)
    }

    /// The opening balance of one cash account in a period, with its own plans.
    func opening(of cashAccount: Account, in period: ForecastPeriod) -> Int {
        let touched = entries.filter {
            $0.accountID == cashAccount.id || $0.fromAccountID == cashAccount.id || $0.toAccountID == cashAccount.id
        }
        let household = cashAccount.isMain
        return FinanceService.periodForecast(
            period: period,
            periods: periods,
            accounts: [cashAccount],
            entries: touched,
            holdings: [],
            fixedCosts: FixedCostScope.applicable(costs: fixedCosts, account: cashAccount, showsDepot: false, includeHousehold: household),
            variableBudgets: variableBudgets,
            splits: splits,
            forecasts: forecasts.filter { $0.accountID == cashAccount.id },
            shopping: household ? shopping : [],
            includePortfolioValue: false,
            countSavingsPlansInCash: true,
            scopedCashAccountIDs: [cashAccount.id],
            householdCashAccountIDs: cashAccountIDs
        ).startBalance
    }

    /// Calculates the liquid balances.
    func liquidForecast(for period: ForecastPeriod) -> PeriodForecast {
        let liquid = accounts.filter { $0.isLiquid && $0.kind != .portfolio && $0.kind != .savingsGroup }
        let liquidIDs = Set(liquid.map(\.id))
        return FinanceService.periodForecast(
            period: period,
            periods: periods,
            accounts: liquid,
            entries: entries,
            holdings: [],
            fixedCosts: fixedCosts,
            variableBudgets: variableBudgets,
            splits: splits,
            forecasts: forecasts.filter { forecast in
                guard let id = forecast.accountID else { return true }
                return liquidIDs.contains(id)
            },
            shopping: shopping,
            scopedCashAccountIDs: liquidIDs,
            householdCashAccountIDs: cashAccountIDs
        )
    }

    /// Uses the depot value when the depot is shown.
    func presented(_ snapshot: PeriodForecast, period: ForecastPeriod) -> PeriodForecast {
        guard showsDepot else { return snapshot }
        var copy = snapshot
        copy.netWorth = HoldingMaintenance.marketValue(of: holdings, through: period.depotValuationDay())
        return copy
    }

    /// Sums the open planned transfers of an account.
    func openTransferTotals(for account: Account, period: ForecastPeriod) -> (income: Int, expenses: Int) {
        let today = Calendar.current.startOfDay(for: .now)
        guard period.end >= today else { return (0, 0) }
        var income = 0
        var expenses = 0
        for forecast in TransferForecastStore.all() where forecast.active {
            if transferForecastIsBooked(forecast, period: period) { continue }
            let incoming = forecast.toAccountID == account.id
            let outgoing = forecast.fromAccountID == account.id
            guard incoming || outgoing else { continue }
            let amount = abs(forecast.amountCents) * dueCount(of: forecast, in: period)
            if incoming { income += amount }
            if outgoing { expenses += amount }
        }
        return (income, expenses)
    }

    /// How often a planned transfer is due in a period, without skipped days.
    func dueCount(of forecast: TransferForecastRecord, in period: ForecastPeriod) -> Int {
        let calendar = Calendar.current
        return CalendarService.nextOccurrences(
            firstDate: forecast.firstDate,
            cadence: forecast.cadence,
            rule: forecast.dueRule,
            day: forecast.dayOfMonth,
            endDate: forecast.endDate,
            through: period.end
        )
        .map { calendar.startOfDay(for: $0) }
        .filter { period.contains($0) && !ForecastSkipStore.isSkipped(.transfer, id: forecast.id, on: $0) }
        .count
    }

    /// Says whether a planned transfer is booked.
    func transferForecastIsBooked(_ forecast: TransferForecastRecord, period: ForecastPeriod) -> Bool {
        if ForecastPeriodLinkStore.covers(.transfer, id: forecast.id, entries: entries, period: period) { return true }
        return entries.contains { entry in
            guard period.contains(entry.date) else { return false }
            return TransferForecastAssignmentStore.forecastID(for: entry.id) == forecast.id
        }
    }
}

/// One line of the overview's forecast list: a forecast, or the header of the savings plans.
public struct ForecastDisplayLine: Identifiable {
    public var id: String
    /// The forecast, or `nil` for the savings header.
    public var item: ForecastListItem?
    /// For the savings header: what the plans already booked.
    public var bookedCents: Int = 0
    /// For the savings header: what the plans still cost.
    public var openCents: Int = 0

    /// Says whether the line is the savings header.
    public var isSavingsHeader: Bool { item == nil }

    /// A line for one forecast.
    init(item: ForecastListItem) {
        id = item.id
        self.item = item
    }

    /// The savings header with its figures.
    init(id: String, bookedCents: Int, openCents: Int) {
        self.id = id
        self.bookedCents = bookedCents
        self.openCents = openCents
    }
}

/// The forecast list of the finance overview, with savings plans grouped under one header.
extension FinanceOverviewData {
    /// Lists the shown forecasts with savings plans grouped.
    ///
    /// - Parameters:
    ///   - period: The selected period.
    ///   - query: The search text; a search opens the savings group.
    ///   - expanded: Whether the person opened the savings group.
    /// - Returns: The lines in date order, the savings header where the first plan falls.
    public func forecastLines(_ period: ForecastPeriod, query: String, expanded: Bool) -> [ForecastDisplayLine] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let groupQuery = !trimmed.isEmpty && L("Sparpläne", "Savings plans").localizedCaseInsensitiveContains(trimmed)
        let items = forecastItems(period).filter { item in
            guard !trimmed.isEmpty else { return true }
            if isSavingsForecast(item), groupQuery { return true }
            return item.title.localizedCaseInsensitiveContains(trimmed)
        }
        let savings = items.filter(isSavingsForecast).sorted { $0.date < $1.date }
        let others = items.filter { !isSavingsForecast($0) }.map { ForecastDisplayLine(item: $0) }
        guard let first = savings.first else { return others }
        let figures = savingsForecastFigures(period: period)
        var group = [ForecastDisplayLine(id: "savings-group", bookedCents: figures.booked, openCents: figures.open)]
        if expanded || !trimmed.isEmpty {
            group += savings.map { ForecastDisplayLine(item: $0) }
        }
        let index = others.firstIndex { ($0.item?.date ?? .distantPast) >= first.date } ?? others.count
        return Array(others[..<index]) + group + Array(others[index...])
    }

    /// Says whether a forecast is a savings plan.
    public func isSavingsForecast(_ item: ForecastListItem) -> Bool {
        guard item.fixedCostID != nil else { return false }
        if let cost = fixedCosts.first(where: { $0.id == item.fixedCostID }) {
            return SavingsPlanFixedCosts.isSavingsCost(cost)
        }
        return SavingsPlanFixedCosts.isManagedName(item.title)
    }

    /// Sums the booked and open savings amounts.
    func savingsForecastFigures(period: ForecastPeriod) -> (booked: Int, open: Int) {
        let savings = forecastItems(period).filter(isSavingsForecast)
        let open = savings.filter { !$0.settled }.reduce(0) { $0 + abs($1.signedCents) }
        let booked = FinanceService.savingsPlanBookedCents(
            entries: entries,
            from: period.start,
            through: period.end,
            accountIDs: account.map { Set([$0.id]) }
        )
        return (booked, open)
    }

    /// Lists the period's forecasts.
    func forecastItems(_ period: ForecastPeriod) -> [ForecastListItem] {
        ForecastSchedule.financeView(
            forecasts: forecasts,
            costs: fixedCosts,
            entries: entries,
            period: period,
            account: account,
            showsDepot: showsDepot,
            budgets: variableBudgets,
            splits: splits,
            shopping: shopping,
            cashAccountIDs: cashAccountIDs
        )
    }
}
