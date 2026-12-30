import Foundation
import LififyCore

/// Open income, expense, and transfer forecasts for the selected account and period.
@MainActor
public enum ForecastSchedule {
    /// Lists income forecasts for the income view.
    public static func incomeView(
        forecasts: [IncomeForecast],
        entries: [LedgerEntry],
        period: ForecastPeriod,
        account: Account?,
        showsDepot: Bool
    ) -> [ForecastListItem] {
        (
            incomeItems(forecasts: forecasts, entries: entries, period: period, account: account, showsDepot: showsDepot)
                + transferItems(entries: entries, period: period, account: account, showsDepot: showsDepot, direction: .incoming)
        )
        .sorted { $0.date < $1.date }
    }

    /// Lists expense forecasts for the expense view.
    public static func expenseView(
        costs: [FixedCost],
        entries: [LedgerEntry],
        period: ForecastPeriod,
        account: Account?,
        showsDepot: Bool,
        budgets: [VariableBudget],
        splits: [TransactionSplit],
        shopping: [ShoppingItem],
        cashAccountIDs: [UUID]
    ) -> [ForecastListItem] {
        (
            expenseItems(costs: costs, entries: entries, period: period, account: account, showsDepot: showsDepot)
                + variableItems(
                    budgets: budgets,
                    entries: entries,
                    splits: splits,
                    period: period,
                    account: account,
                    showsDepot: showsDepot,
                    cashAccountIDs: cashAccountIDs
                )
                + shoppingItems(shopping: shopping, entries: entries, period: period, account: account, showsDepot: showsDepot)
                + transferItems(entries: entries, period: period, account: account, showsDepot: showsDepot, direction: .outgoing)
        )
        .sorted { $0.date < $1.date }
    }

    /// Lists all forecasts for the finance view.
    public static func financeView(
        forecasts: [IncomeForecast],
        costs: [FixedCost],
        entries: [LedgerEntry],
        period: ForecastPeriod,
        account: Account?,
        showsDepot: Bool,
        budgets: [VariableBudget],
        splits: [TransactionSplit],
        shopping: [ShoppingItem],
        cashAccountIDs: [UUID]
    ) -> [ForecastListItem] {
        (
            incomeItems(forecasts: forecasts, entries: entries, period: period, account: account, showsDepot: showsDepot)
                + expenseItems(costs: costs, entries: entries, period: period, account: account, showsDepot: showsDepot)
                + variableItems(
                    budgets: budgets,
                    entries: entries,
                    splits: splits,
                    period: period,
                    account: account,
                    showsDepot: showsDepot,
                    cashAccountIDs: cashAccountIDs
                )
                + shoppingItems(shopping: shopping, entries: entries, period: period, account: account, showsDepot: showsDepot)
                + transferItems(entries: entries, period: period, account: account, showsDepot: showsDepot, direction: .both)
        )
        .sorted { $0.date < $1.date }
    }

    /// Whether a transfer comes in or goes out.
    private enum TransferDirection {
        case incoming
        case outgoing
        case both
    }

    /// Builds the income entries.
    private static func incomeItems(
        forecasts: [IncomeForecast],
        entries: [LedgerEntry],
        period: ForecastPeriod,
        account: Account?,
        showsDepot: Bool
    ) -> [ForecastListItem] {
        guard !showsDepot else { return [] }
        let today = Calendar.current.startOfDay(for: FinanceClock.now)
        guard period.end >= today else { return [] }
        let chosen = forecasts.filter { forecast in
            guard forecast.isActive else { return false }
            guard let account else { return true }
            return forecast.accountID == account.id
        }
        return chosen.flatMap { forecast in
            let settled = incomeIsBooked(forecast, entries: entries, period: period)
                || ForecastPeriodLinkStore.covers(.income, id: forecast.id, entries: entries, period: period)
            let dates = CalendarService.nextOccurrences(
                firstDate: forecast.firstPaymentDate, cadence: forecast.cadence, rule: forecast.dueRule,
                day: forecast.dayOfMonth, endDate: forecast.endPaymentDate, through: period.end
            )
            return dueDays(dates, in: period, skipped: .income, id: forecast.id).map { day in
                ForecastListItem(
                    id: "income-\(forecast.id.uuidString)-\(day.dayKey)", title: forecast.name, date: day,
                    signedCents: abs(forecast.amountCents), kind: .income(forecast), settled: settled
                )
            }
        }
        .sorted { $0.date < $1.date }
    }

    /// The day starts of schedule dates inside a period, without the days skipped for that forecast.
    private static func dueDays(_ dates: [Date], in period: ForecastPeriod, skipped kind: ForecastRefKind, id: UUID) -> [Date] {
        dates
            .map { Calendar.current.startOfDay(for: $0) }
            .filter { period.contains($0) && !ForecastSkipStore.isSkipped(kind, id: id, on: $0) }
    }

    /// Builds the fixed cost entries.
    private static func expenseItems(
        costs: [FixedCost],
        entries: [LedgerEntry],
        period: ForecastPeriod,
        account: Account?,
        showsDepot: Bool
    ) -> [ForecastListItem] {
        guard !showsDepot else { return [] }
        let today = Calendar.current.startOfDay(for: FinanceClock.now)
        guard period.end >= today else { return [] }
        let chosen = FixedCostScope.applicable(
            costs: costs.filter(\.isActive),
            account: account,
            showsDepot: showsDepot,
            includeHousehold: account == nil || account?.isMain == true
        )
        return FinanceService.scheduledCharges(costs: chosen, entries: entries, from: period.start, through: period.end)
        .filter { charge in
            !ForecastSkipStore.isSkipped(.fixed, id: charge.costID, on: charge.date)
        }
        .map { charge in
            let linked = ForecastPeriodLinkStore.covers(.fixed, id: charge.costID, entries: entries, period: period)
            return ForecastListItem(
                id: charge.id, title: charge.title, date: charge.date,
                signedCents: -charge.amount, kind: .expense(charge.costID), settled: charge.isPaid || linked
            )
        }
    }

    /// Builds the variable budget entries.
    private static func variableItems(
        budgets: [VariableBudget],
        entries: [LedgerEntry],
        splits: [TransactionSplit],
        period: ForecastPeriod,
        account: Account?,
        showsDepot: Bool,
        cashAccountIDs: [UUID]
    ) -> [ForecastListItem] {
        guard !showsDepot else { return [] }
        let today = Calendar.current.startOfDay(for: FinanceClock.now)
        guard period.end >= today else { return [] }
        let scope = account.map { Set([$0.id]) }
        let spentThrough = min(FinanceClock.now, period.end)
        return budgets.compactMap { budget in
            let plan = VariableBudgetAccounts.planCents(budget: budget, scopedAccountIDs: scope, cashAccountIDs: cashAccountIDs)
            guard plan > 0 else { return nil }
            let spent = FinanceService.variableSpent(
                budgetID: budget.id, from: period.start, through: spentThrough,
                entries: entries, splits: splits, accountID: account?.id
            )
            let open = max(plan - spent, 0)
            if ForecastSkipStore.isSkipped(.variable, id: budget.id, on: period.end) { return nil }
            let settled = open == 0
            guard settled || open > 0 else { return nil }
            return ForecastListItem(
                id: "variable-\(budget.id.uuidString)-\(period.id)", title: budget.name, date: period.end,
                signedCents: -(open > 0 ? open : plan), kind: .variable(budget.id), settled: settled
            )
        }
    }

    /// Builds the shopping entries.
    private static func shoppingItems(
        shopping: [ShoppingItem],
        entries: [LedgerEntry],
        period: ForecastPeriod,
        account: Account?,
        showsDepot: Bool
    ) -> [ForecastListItem] {
        guard !showsDepot else { return [] }
        guard account == nil || account?.isMain == true else { return [] }
        let today = Calendar.current.startOfDay(for: FinanceClock.now)
        guard period.end >= today else { return [] }
        let calendar = Calendar.current
        return shopping.compactMap { item in
            guard let planned = item.plannedDate else { return nil }
            let day = calendar.startOfDay(for: planned)
            guard period.contains(day) else { return nil }
            if ForecastSkipStore.isSkipped(.shopping, id: item.id, on: day) { return nil }
            let bookings = FinanceService.shoppingBookings(for: item.id, entries: entries, period: period)
            let amount = bookings.isEmpty
                ? abs(item.amountCents)
                : bookings.reduce(0) { $0 + abs($1.amountCents) }
            return ForecastListItem(
                id: "shopping-\(item.id.uuidString)", title: item.name, date: day,
                signedCents: -amount, kind: .shopping(item.id), settled: item.isPurchased || !bookings.isEmpty
            )
        }
    }

    /// Builds the planned transfer entries.
    private static func transferItems(
        entries: [LedgerEntry],
        period: ForecastPeriod,
        account: Account?,
        showsDepot: Bool,
        direction: TransferDirection
    ) -> [ForecastListItem] {
        guard !showsDepot, let account else { return [] }
        let today = Calendar.current.startOfDay(for: FinanceClock.now)
        guard period.end >= today else { return [] }
        return TransferForecastStore.all().filter(\.active).flatMap { forecast -> [ForecastListItem] in
            guard let signed = signedAmount(of: forecast, for: account, direction: direction) else { return [] }
            let settled = transferIsBooked(forecast.id, entries: entries, period: period)
            let dates = CalendarService.nextOccurrences(
                firstDate: forecast.firstDate, cadence: forecast.cadence, rule: forecast.dueRule,
                day: forecast.dayOfMonth, endDate: forecast.endDate, through: period.end
            )
            return dueDays(dates, in: period, skipped: .transfer, id: forecast.id).map { day in
                ForecastListItem(
                    id: "transfer-\(forecast.id.uuidString)-\(day.dayKey)", title: forecast.name, date: day,
                    signedCents: signed, kind: .transfer(forecast), settled: settled
                )
            }
        }
        .sorted { $0.date < $1.date }
    }

    /// The amount a planned transfer adds to (positive) or takes from (negative) an account in the
    /// chosen direction, or `nil` when it does not touch the account that way.
    private static func signedAmount(of forecast: TransferForecastRecord, for account: Account, direction: TransferDirection) -> Int? {
        let amount = abs(forecast.amountCents)
        switch direction {
        case .incoming:
            return forecast.toAccountID == account.id ? amount : nil
        case .outgoing:
            return forecast.fromAccountID == account.id ? -amount : nil
        case .both:
            if forecast.fromAccountID == account.id { return -amount }
            return forecast.toAccountID == account.id ? amount : nil
        }
    }

    /// Says whether the income is already booked: an entry assigned to the forecast, or one that
    /// names its IBAN, lies in the period. Other income never settles it.
    static func incomeIsBooked(_ forecast: IncomeForecast, entries: [LedgerEntry], period: ForecastPeriod) -> Bool {
        let ibans = IncomeAssignmentStore.ibans(for: forecast.id)
        return entries.contains { entry in
            guard entry.kind == .income, period.contains(entry.date) else { return false }
            if IncomeAssignmentStore.forecastID(forEntryID: entry.id) == forecast.id { return true }
            guard !ibans.isEmpty else { return false }
            let notes = entry.notes.replacingOccurrences(of: " ", with: "").uppercased()
            return ibans.contains { notes.contains($0) }
        }
    }

    /// Says whether the planned transfer is booked.
    private static func transferIsBooked(_ forecastID: UUID, entries: [LedgerEntry], period: ForecastPeriod) -> Bool {
        if ForecastPeriodLinkStore.covers(.transfer, id: forecastID, entries: entries, period: period) { return true }
        return entries.contains { entry in
            period.contains(entry.date) && TransferForecastAssignmentStore.forecastID(for: entry.id) == forecastID
        }
    }
}
