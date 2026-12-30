import Foundation
import LififyCore

/// The finance periods and the forecast of one period: income, fixed and variable costs, balances.
extension FinanceService {
    /// Builds the finance periods from the primary income or calendar months.
    ///
    /// - Parameters:
    ///   - primary: The primary income, or `nil` for calendar months.
    ///   - earliest: The first day of the first period.
    ///   - latest: The last day the list must cover.
    ///   - bookedPayments: The days real salary arrived (``SalaryPaydays/bookedDays(for:entries:now:)``).
    ///     A period then starts on the real day instead of the planned one; without them the plan holds.
    public static func forecastPeriods(
        primary: IncomeForecast?,
        earliest: Date,
        latest: Date,
        bookedPayments: [Date] = []
    ) -> [ForecastPeriod] {
        let calendar = Calendar.current
        let floor = calendar.startOfDay(for: earliest)
        let horizon = calendar.startOfDay(for: latest)
        guard let primary else {
            return monthPeriods(from: floor, through: horizon)
        }
        let starts = SalaryPaydays.adjust(
            planned: salaryDays(of: primary, from: floor, through: horizon), booked: bookedPayments
        )
        var periods: [ForecastPeriod] = []
        for (start, next) in zip(starts, starts.dropFirst()) {
            guard let end = calendar.date(byAdding: .day, value: -1, to: next) else { continue }
            if let period = clippedPeriod(start: start, end: end, floor: floor, horizon: horizon) {
                periods.append(period)
            }
        }
        return periods.isEmpty ? monthPeriods(from: floor, through: horizon) : periods
    }

    /// The distinct pay days of the main income, from 45 days before the floor (or its first
    /// payment, if earlier) up to a year past the horizon, so the periods around both ends close.
    static func salaryDays(of primary: IncomeForecast, from floor: Date, through horizon: Date) -> [Date] {
        let calendar = Calendar.current
        let lookback = calendar.date(byAdding: .day, value: -45, to: floor) ?? floor
        let origin = min(calendar.startOfDay(for: primary.firstPaymentDate), lookback)
        let searchEnd = calendar.date(byAdding: .year, value: 1, to: horizon) ?? horizon
        let occurrences = CalendarService.nextOccurrences(
            firstDate: origin,
            cadence: primary.cadence,
            rule: primary.dueRule,
            day: primary.dayOfMonth,
            endDate: nil,
            through: searchEnd
        )
        .map { calendar.startOfDay(for: $0) }
        var unique: [Date] = []
        for date in occurrences where unique.last != date {
            unique.append(date)
        }
        return unique
    }

    /// Calculates all figures of one period.
    ///
    /// - Parameters:
    ///   - period: The period to calculate.
    ///   - periods: All periods, used to project future balances.
    ///   - accounts: The accounts in scope.
    ///   - entries: The bookings in scope.
    ///   - holdings: The depot positions in scope.
    ///   - fixedCosts: The fixed costs in scope.
    ///   - variableBudgets: The variable budgets in scope.
    ///   - splits: The booking splits.
    ///   - forecasts: The income forecasts in scope.
    ///   - shopping: The shopping items in scope.
    ///   - now: The current time.
    ///   - incomePredicate: Limits which income bookings count, if set.
    ///   - includePortfolioValue: Whether balances contain the depot's market value.
    ///   - countSavingsPlansInCash: Whether savings plans reduce projected cash.
    ///   - scopedCashAccountIDs: The cash accounts a view is limited to.
    ///   - householdCashAccountIDs: All cash accounts of the household.
    /// - Returns: Booked, open, and projected figures with the period's events.
    public static func periodForecast(
        period: ForecastPeriod,
        periods: [ForecastPeriod],
        accounts: [Account],
        entries: [LedgerEntry],
        holdings: [PortfolioHolding],
        fixedCosts: [FixedCost],
        variableBudgets: [VariableBudget],
        splits: [TransactionSplit],
        forecasts: [IncomeForecast],
        shopping: [ShoppingItem],
        now: Date = FinanceClock.now,
        incomePredicate: ((LedgerEntry) -> Bool)? = nil,
        includePortfolioValue: Bool = false,
        countSavingsPlansInCash: Bool = true,
        scopedCashAccountIDs: Set<UUID>? = nil,
        householdCashAccountIDs: [UUID] = []
    ) -> PeriodForecast {
        var scope = forecastScope(
            period: period, periods: periods, accounts: accounts, entries: entries, holdings: holdings,
            fixedCosts: fixedCosts, variableBudgets: variableBudgets, splits: splits, forecasts: forecasts,
            shopping: shopping, now: now, includePortfolioValue: includePortfolioValue,
            countSavingsPlansInCash: countSavingsPlansInCash, scopedCashAccountIDs: scopedCashAccountIDs,
            householdCashAccountIDs: householdCashAccountIDs
        )
        let interest = interestIncome(scope)
        scope.dividends += interest
        var result = periodFigures(scope, incomePredicate: incomePredicate)
        result.interest = interest.filter { period.contains(Calendar.current.startOfDay(for: $0.date)) }
        return result
    }

    /// Prepares the inputs of one period's calculation; the parameters are those of ``periodForecast``.
    static func forecastScope(
        period: ForecastPeriod, periods: [ForecastPeriod], accounts: [Account], entries: [LedgerEntry],
        holdings: [PortfolioHolding], fixedCosts: [FixedCost], variableBudgets: [VariableBudget],
        splits: [TransactionSplit], forecasts: [IncomeForecast], shopping: [ShoppingItem], now: Date,
        includePortfolioValue: Bool, countSavingsPlansInCash: Bool, scopedCashAccountIDs: Set<UUID>?,
        householdCashAccountIDs: [UUID]
    ) -> ForecastScope {
        let cashIDs = householdCashAccountIDs.isEmpty
            ? accounts.filter { $0.kind != .portfolio && $0.kind != .savingsGroup }.map(\.id)
            : householdCashAccountIDs
        let activeFixed = fixedCosts.filter(\.isActive)
        return ForecastScope(
            period: period, periods: periods, accounts: accounts, entries: entries, holdings: holdings,
            activeFixed: activeFixed,
            cashFixed: countSavingsPlansInCash ? activeFixed : activeFixed.filter { !SavingsPlanFixedCosts.isSavingsCost($0) },
            budgets: variableBudgets, splits: splits, forecasts: forecasts, shopping: shopping,
            now: now, today: Calendar.current.startOfDay(for: now),
            includePortfolioValue: includePortfolioValue, scopedCashAccountIDs: scopedCashAccountIDs, cashIDs: cashIDs,
            variablePlan: VariableBudgetAccounts.planCents(
                budgets: variableBudgets, scopedAccountIDs: scopedCashAccountIDs, cashAccountIDs: cashIDs
            ),
            dividends: DividendReportBuilder.plannedIncome(
                entries: entries, holdings: holdings, accountIDs: Set(accounts.map(\.id)), now: now
            )
        )
    }

    /// The booked and still open costs of a period.
    struct CostFigures {
        let fixedDates: [(date: Date, amount: Int, title: String, costID: UUID)]
        let bookedExpenses: Int
        let bookedVariable: Int
        let remainingFixed: Int
        let remainingVariable: Int
        let bias: (applied: Int, planned: Int)
    }

    /// Sums the booked expenses and what fixed costs, variable budgets, and shopping still cost.
    static func costFigures(_ scope: ForecastScope) -> CostFigures {
        let period = scope.period
        let fixedDates = fixedOccurrences(costs: scope.activeFixed, from: period.start, through: period.end)
        let bookedVariable = variableSpent(
            in: period, budgets: scope.budgets, entries: scope.entries, splits: scope.splits,
            through: min(scope.now, period.end)
        )
        return CostFigures(
            fixedDates: fixedDates,
            bookedExpenses: signedSum(entries: scope.entries, kind: .expense, from: period.start, through: period.end),
            bookedVariable: bookedVariable,
            remainingFixed: remainingFixedCents(fixedDates, scope: scope),
            remainingVariable: remainingVariableCents(scope),
            bias: shoppingBias(shopping: scope.shopping, entries: scope.entries, period: period)
        )
    }

    /// Builds the forecast of a prepared period: income, costs, balances, and events.
    static func periodFigures(_ scope: ForecastScope, incomePredicate: ((LedgerEntry) -> Bool)?) -> PeriodForecast {
        let period = scope.period
        let income = incomeFigures(scope, predicate: incomePredicate)
        let costs = costFigures(scope)
        let balances = periodBalances(scope)
        let isPast = period.end < scope.today
        return PeriodForecast(
            netWorth: netWorth(scope, balances: balances),
            income: income.total,
            expenses: costs.bookedExpenses,
            startBalance: balances.start,
            endBalance: balances.end,
            remainingFixed: costs.remainingFixed,
            remainingVariable: costs.remainingVariable,
            biasApplied: costs.bias.applied,
            biasPlanned: costs.bias.planned,
            bookedIncome: income.booked,
            bookedExpenses: costs.bookedExpenses,
            bookedFixed: bookedFixedAmount(occurrences: costs.fixedDates, entries: scope.entries, from: period.start, through: period.end),
            bookedVariable: costs.bookedVariable,
            openIncome: income.open,
            openExpenses: isPast ? 0 : costs.remainingFixed + costs.remainingVariable + costs.bias.planned,
            events: eventLines(
                period: period, entries: scope.entries, accounts: scope.accounts, fixedCosts: scope.activeFixed,
                forecasts: scope.forecasts, shopping: scope.shopping, dividends: scope.dividends
            )
        )
    }

    /// The prepared inputs of one period's calculation.
    struct ForecastScope {
        let period: ForecastPeriod
        let periods: [ForecastPeriod]
        var accounts: [Account]
        let entries: [LedgerEntry]
        let holdings: [PortfolioHolding]
        var activeFixed: [FixedCost]
        var cashFixed: [FixedCost]
        var budgets: [VariableBudget]
        let splits: [TransactionSplit]
        var forecasts: [IncomeForecast]
        var shopping: [ShoppingItem]
        let now: Date
        let today: Date
        let includePortfolioValue: Bool
        var scopedCashAccountIDs: Set<UUID>?
        var cashIDs: [UUID]
        var variablePlan: Int
        /// Expected dividends and interest that count as income while their switches are on.
        var dividends: [DividendForecastPayment]

        /// The depot at its current prices.
        var holdingsValue: Int {
            holdings.reduce(0) { $0 + Int(($1.quantity * Double($1.currentPriceCents)).rounded()) }
        }
    }

    /// Adds booked income to what each forecast still expects.
    ///
    /// A forecast is open until a booking is assigned to it (or it is covered or skipped), so a
    /// salary never hides another forecast such as an insurance payout. Income that no forecast
    /// claims counts as booked only.
    static func incomeFigures(
        _ scope: ForecastScope,
        predicate: ((LedgerEntry) -> Bool)?
    ) -> (total: Int, booked: Int, open: Int) {
        let period = scope.period
        let settled = Dictionary(scope.forecasts.map { forecast in
            (forecast.id, ForecastSchedule.incomeIsBooked(forecast, entries: scope.entries, period: period))
        }, uniquingKeysWith: { first, _ in first })
        let open = (incomeOccurrences(forecasts: scope.forecasts, from: period.start, through: period.end)
            + dividendOccurrences(scope.dividends, from: period.start, through: period.end))
            .filter { item in
                if ForecastSkipStore.isSkipped(.income, id: item.forecastID, on: item.date) { return false }
                if settled[item.forecastID] == true { return false }
                return !ForecastPeriodLinkStore.covers(.income, id: item.forecastID, entries: scope.entries, period: period)
            }
            .reduce(0) { $0 + $1.amount }
        let source = predicate.map { test in scope.entries.filter { $0.kind != .income || test($0) } } ?? scope.entries
        let booked = signedSum(entries: source, kind: .income, from: period.start, through: period.end)
        return (booked + open, booked, open)
    }

    /// Sums the fixed costs not yet paid, skipped, or covered.
    static func remainingFixedCents(
        _ occurrences: [(date: Date, amount: Int, title: String, costID: UUID)],
        scope: ForecastScope
    ) -> Int {
        occurrences
            .filter { occurrence in
                if ForecastSkipStore.isSkipped(.fixed, id: occurrence.costID, on: occurrence.date) { return false }
                if ForecastPeriodLinkStore.covers(.fixed, id: occurrence.costID, entries: scope.entries, period: scope.period) {
                    return false
                }
                guard let match = matchingExpense(occurrence, entries: scope.entries) else { return true }
                return match.date > scope.now
            }
            .reduce(0) { $0 + $1.amount }
    }

    /// Returns the variable budget still open: each budget keeps its own remainder, so a budget that
    /// went over its amount does not use up another one. A finished period has none.
    static func remainingVariableCents(_ scope: ForecastScope) -> Int {
        guard scope.period.end >= scope.today else { return 0 }
        return scope.budgets.reduce(0) { partial, budget in
            guard !ForecastSkipStore.isSkipped(.variable, id: budget.id, on: scope.period.end) else { return partial }
            let plan = VariableBudgetAccounts.planCents(
                budget: budget,
                scopedAccountIDs: scope.scopedCashAccountIDs,
                cashAccountIDs: scope.cashIDs
            )
            let spent = variableSpent(
                budgetID: budget.id,
                from: scope.period.start,
                through: min(scope.now, scope.period.end),
                entries: scope.entries,
                splits: scope.splits
            )
            return partial + max(plan - spent, 0)
        }
    }

    /// Calculates the opening and closing balance of the period.
    static func periodBalances(_ scope: ForecastScope) -> (start: Int, end: Int, closingHoldings: Int) {
        let calendar = Calendar.current
        let periodStart = calendar.startOfDay(for: scope.period.start)
        let dayBefore = calendar.date(byAdding: .day, value: -1, to: periodStart) ?? periodStart
        let opening = scope.includePortfolioValue ? HoldingMaintenance.marketValue(of: scope.holdings, through: dayBefore) : 0
        let closing = scope.includePortfolioValue ? HoldingMaintenance.marketValue(of: scope.holdings, through: scope.period.end) : 0
        let startCash = periodStart <= scope.today
            ? cashBalanceBeforePeriod(accounts: scope.accounts, entries: scope.entries, start: periodStart)
            : projectedCash(on: dayBefore, scope: scope)
        return (startCash + opening, projectedCash(on: scope.period.end, scope: scope) + closing, closing)
    }

    /// Projects cash with the scope's plans.
    static func projectedCash(on day: Date, scope: ForecastScope) -> Int {
        projectedCash(
            on: day,
            chargeVariableThroughEnd: true,
            today: scope.today,
            now: scope.now,
            periods: scope.periods,
            accounts: scope.accounts,
            entries: scope.entries,
            fixedCosts: scope.cashFixed,
            forecasts: scope.forecasts,
            shopping: scope.shopping,
            variablePlan: scope.variablePlan,
            budgets: scope.budgets,
            splits: scope.splits,
            dividends: scope.dividends
        )
    }

    /// Returns live net worth now, the closing value of a past period, or the forecast of a future one.
    static func netWorth(_ scope: ForecastScope, balances: (start: Int, end: Int, closingHoldings: Int)) -> Int {
        if scope.period.contains(scope.today) {
            let depot = scope.includePortfolioValue
                ? HoldingMaintenance.marketValue(of: scope.holdings, through: scope.now)
                : scope.holdingsValue
            return cashBalance(accounts: scope.accounts, entries: scope.entries, through: endOfDay(scope.now)) + depot
        }
        if scope.period.end < scope.today {
            return cashBalance(accounts: scope.accounts, entries: scope.entries, through: endOfDay(scope.period.end))
                + balances.closingHoldings
        }
        return balances.end + (scope.includePortfolioValue ? 0 : scope.holdingsValue)
    }

    /// Builds calendar month periods.
    static func monthPeriods(from floor: Date, through horizon: Date) -> [ForecastPeriod] {
        let calendar = Calendar.current
        var periods: [ForecastPeriod] = []
        var cursor = calendar.date(from: calendar.dateComponents([.year, .month], from: floor)) ?? floor
        while cursor <= horizon {
            guard let next = calendar.date(byAdding: .month, value: 1, to: cursor),
                  let end = calendar.date(byAdding: .day, value: -1, to: next)
            else { break }
            if let period = clippedPeriod(start: cursor, end: end, floor: floor, horizon: horizon) {
                periods.append(period)
            }
            cursor = next
        }
        return periods
    }

    /// The first period starts on the first booking or opening balance, not on an earlier payday.
    static func clippedPeriod(start: Date, end: Date, floor: Date, horizon: Date) -> ForecastPeriod? {
        let calendar = Calendar.current
        var start = calendar.startOfDay(for: start)
        let end = calendar.startOfDay(for: end)
        if end < floor || start > horizon { return nil }
        if start < floor { start = floor }
        guard start <= end else { return nil }
        return ForecastPeriod(start: start, end: end)
    }
}
