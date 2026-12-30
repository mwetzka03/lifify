import Foundation
import LififyCore

/// The cash a period is still expected to bring or cost, day by day, and the forecast lines behind it.
extension FinanceService {
    /// Projects the cash balance on a future day.
    static func projectedCash(
        on day: Date,
        chargeVariableThroughEnd: Bool,
        today: Date,
        now: Date,
        periods: [ForecastPeriod],
        accounts: [Account],
        entries: [LedgerEntry],
        fixedCosts: [FixedCost],
        forecasts: [IncomeForecast],
        shopping: [ShoppingItem],
        variablePlan: Int,
        budgets: [VariableBudget],
        splits: [TransactionSplit],
        dividends: [DividendForecastPayment] = []
    ) -> Int {
        let calendar = Calendar.current
        let target = calendar.startOfDay(for: day)
        if target < today {
            return cashBalance(accounts: accounts, entries: entries, through: endOfDay(day))
        }
        let actual = cashBalance(accounts: accounts, entries: entries, through: endOfDay(now))
        let income = incomeStillToReceive(
            forecasts: forecasts, entries: entries, from: today, through: target, now: now,
            periods: periods, dividends: dividends
        )
        let fixed = fixedStillToPay(costs: fixedCosts, entries: entries, from: today, through: target, now: now, periods: periods)
        let shoppingCost = shoppingStillToPay(shopping: shopping, entries: entries, through: target, now: now, periods: periods)
        let variable = variableStillToPay(
            through: target, chargeThroughEnd: chargeVariableThroughEnd, today: today, now: now, periods: periods,
            variablePlan: variablePlan, budgets: budgets, entries: entries, splits: splits
        )
        let otherFutureExpenses = unplannedFutureExpenses(fixedCosts: fixedCosts, entries: entries, from: today, through: target, now: now)
        let transfers = transferForecastNet(accounts: accounts, entries: entries, from: today, through: target, now: now, periods: periods)
        return actual + income - fixed - shoppingCost - variable - otherFutureExpenses
            + futureRefunds(entries, after: now, through: target) + transfers
    }

    /// Future-dated expenses that no fixed cost, budget, or shopping item already plans for.
    ///
    /// - Parameters:
    ///   - fixedCosts: The fixed costs whose matched bookings are left out.
    ///   - entries: All bookings.
    ///   - from: The first day of fixed-cost occurrences.
    ///   - through: The last day counted.
    ///   - now: Bookings after this moment count as future.
    /// - Returns: The sum of the absolute amounts.
    static func unplannedFutureExpenses(
        fixedCosts: [FixedCost], entries: [LedgerEntry], from: Date, through: Date, now: Date
    ) -> Int {
        var coveredExpenses = Set<UUID>()
        for occurrence in fixedOccurrences(costs: fixedCosts, from: from, through: through) {
            if let match = matchingExpense(occurrence, entries: entries) {
                coveredExpenses.insert(match.id)
            }
        }
        let limit = endOfDay(through)
        return entries.reduce(0) { partial, entry in
            guard entry.kind == .expense, entry.variableBudgetID == nil, entry.date > now else { return partial }
            guard entry.date <= limit else { return partial }
            if entry.fixedCostID != nil || entry.shoppingItemID != nil { return partial }
            guard !coveredExpenses.contains(entry.id) else { return partial }
            return partial + abs(entry.amountCents)
        }
    }

    /// Refunds booked for a later day up to a target day.
    static func futureRefunds(_ entries: [LedgerEntry], after now: Date, through target: Date) -> Int {
        entries
            .filter { BookingClassification.isRefund($0) && $0.date > now && $0.date <= endOfDay(target) }
            .reduce(0) { $0 + abs($1.amountCents) }
    }

    /// Sums income still expected before a day.
    ///
    /// Each forecast is open until a booking is assigned to it in its period, so a salary booked
    /// today never hides another forecast. Bookings dated after `now` count as expected too.
    static func incomeStillToReceive(
        forecasts: [IncomeForecast],
        entries: [LedgerEntry],
        from: Date,
        through: Date,
        now: Date,
        periods: [ForecastPeriod],
        dividends: [DividendForecastPayment] = []
    ) -> Int {
        let byID = Dictionary(forecasts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let planned = (incomeOccurrences(forecasts: forecasts, from: from, through: through)
            + dividendOccurrences(dividends, from: from, through: through))
            .filter { !forecastHidden(.income, id: $0.forecastID, on: $0.date, entries: entries, periods: periods) }
            .filter { !incomeIsSettled(byID[$0.forecastID], on: $0.date, entries: entries, periods: periods) }
            .reduce(0) { $0 + $1.amount }
        let start = Calendar.current.startOfDay(for: from)
        let bookedAhead = entries
            .filter {
                $0.kind == .income && !BookingClassification.isRefund($0)
                    && $0.date > now && $0.date >= start && $0.date <= endOfDay(through)
            }
            .reduce(0) { $0 + abs($1.amountCents) }
        return planned + bookedAhead
    }

    /// Says whether a booking assigned to the forecast lies in the period of the date.
    static func incomeIsSettled(
        _ forecast: IncomeForecast?, on date: Date, entries: [LedgerEntry], periods: [ForecastPeriod]
    ) -> Bool {
        guard let forecast, let period = periods.first(where: { $0.contains(date) }) else { return false }
        return ForecastSchedule.incomeIsBooked(forecast, entries: entries, period: period)
    }

    /// Sums fixed costs still to pay before a day.
    static func fixedStillToPay(
        costs: [FixedCost],
        entries: [LedgerEntry],
        from: Date,
        through: Date,
        now: Date,
        periods: [ForecastPeriod]
    ) -> Int {
        fixedOccurrences(costs: costs, from: from, through: through).reduce(0) { partial, occurrence in
            if forecastHidden(.fixed, id: occurrence.costID, on: occurrence.date, entries: entries, periods: periods) {
                return partial
            }
            if let match = matchingExpense(occurrence, entries: entries) {
                return match.date > now ? partial + abs(match.amountCents) : partial
            }
            return partial + occurrence.amount
        }
    }

    /// Sums shopping items still to pay before a day.
    static func shoppingStillToPay(
        shopping: [ShoppingItem],
        entries: [LedgerEntry],
        through target: Date,
        now: Date,
        periods: [ForecastPeriod]
    ) -> Int {
        let limit = Calendar.current.startOfDay(for: target)
        return shopping.reduce(0) { partial, item in
            guard !item.isPurchased, let planned = item.plannedDate else { return partial }
            let day = Calendar.current.startOfDay(for: planned)
            guard day <= limit else { return partial }
            if forecastHidden(.shopping, id: item.id, on: day, entries: entries, periods: periods) { return partial }
            if let entry = entries.first(where: { $0.shoppingItemID == item.id }), entry.date <= now {
                return partial
            }
            return partial + abs(item.amountCents)
        }
    }

    /// Says whether a forecast is skipped or already covered.
    static func forecastHidden(
        _ kind: ForecastRefKind,
        id: UUID,
        on day: Date,
        entries: [LedgerEntry],
        periods: [ForecastPeriod]
    ) -> Bool {
        if ForecastSkipStore.isSkipped(kind, id: id, on: day) { return true }
        guard let period = periods.first(where: { $0.contains(day) }) else { return false }
        return ForecastPeriodLinkStore.covers(kind, id: id, entries: entries, period: period)
    }

    /// Sums variable budget still to spend before a day.
    static func variableStillToPay(
        through target: Date,
        chargeThroughEnd: Bool,
        today: Date,
        now: Date,
        periods: [ForecastPeriod],
        variablePlan: Int,
        budgets: [VariableBudget],
        entries: [LedgerEntry],
        splits: [TransactionSplit]
    ) -> Int {
        let day = Calendar.current.startOfDay(for: target)
        return periods.reduce(0) { partial, period in
            let include = chargeThroughEnd ? period.end <= day : period.end < day
            guard include, period.end >= today else { return partial }
            return partial + remainingVariable(in: period, today: today, now: now, variablePlan: variablePlan,
                                               budgets: budgets, entries: entries, splits: splits)
        }
    }

    /// What the budgets still cost in one period, each budget on its own: one that went over its
    /// amount does not use up another. A scoped plan is shared out by the budgets' amounts.
    static func remainingVariable(
        in period: ForecastPeriod, today: Date, now: Date, variablePlan: Int,
        budgets: [VariableBudget], entries: [LedgerEntry], splits: [TransactionSplit]
    ) -> Int {
        let full = budgets.reduce(0) { $0 + abs($1.monthlyAmountCents) }
        guard full > 0 else { return 0 }
        return budgets.reduce(0) { partial, budget in
            guard !ForecastSkipStore.isSkipped(.variable, id: budget.id, on: period.end) else { return partial }
            let share = Int((Double(variablePlan) * Double(abs(budget.monthlyAmountCents)) / Double(full)).rounded())
            let spent = period.start <= today
                ? variableSpent(budgetID: budget.id, from: period.start, through: min(now, period.end), entries: entries, splits: splits)
                : 0
            return partial + max(share - spent, 0)
        }
    }

    /// Forecast interest on the depot's cash account, compounded monthly.
    ///
    /// Each month end's projected balance of that account earns a twelfth of the yearly rate,
    /// paid on the next first. Earlier payouts are part of later balances, so interest earns
    /// interest. Only payouts after today count.
    ///
    /// - Parameter scope: The period's inputs.
    /// - Returns: The payouts through the period end, or none while the switch is off.
    static func interestIncome(_ scope: ForecastScope) -> [DividendForecastPayment] {
        guard CashInterest.isEnabled,
              let accountID = CashInterest.accountID(in: scope.accounts),
              let account = scope.accounts.first(where: { $0.id == accountID }) else { return [] }
        var own = accountScope(scope, account: account)
        var paid: [DividendForecastPayment] = []
        for month in CashInterest.payouts(after: scope.now, through: scope.period.end) {
            let balance = projectedCash(on: month.monthEnd, scope: own)
            let cents = CashInterest.monthlyCents(on: balance, percent: CashInterest.annualPercent)
            guard cents > 0 else { continue }
            let payout = DividendForecastPayment(
                key: account.id.uuidString,
                name: Strings.Finance.interestForecast,
                date: month.payout,
                cents: cents,
                accountID: account.id
            )
            paid.append(payout)
            own.dividends.append(payout)
        }
        return paid
    }

    /// The same inputs, narrowed to one cash account.
    static func accountScope(_ scope: ForecastScope, account: Account) -> ForecastScope {
        var own = scope
        own.accounts = [account]
        own.activeFixed = scope.activeFixed.filter { $0.accountID == account.id }
        own.cashFixed = scope.cashFixed.filter { $0.accountID == account.id }
        own.budgets = scope.budgets.filter { $0.accountID == account.id }
        own.forecasts = scope.forecasts.filter { $0.accountID == account.id }
        own.shopping = []
        own.scopedCashAccountIDs = [account.id]
        own.cashIDs = [account.id]
        own.variablePlan = VariableBudgetAccounts.planCents(budgets: own.budgets, scopedAccountIDs: [account.id], cashAccountIDs: [account.id])
        own.dividends = scope.dividends.filter { $0.accountID == account.id }
        return own
    }

    /// Expected dividends in a range, shaped like income forecast dates.
    ///
    /// A projection always belongs to a held position, so its key is that position's identifier.
    ///
    /// - Parameters:
    ///   - dividends: The expected payments.
    ///   - from: The first day.
    ///   - through: The last day.
    /// - Returns: The payments inside the range.
    static func dividendOccurrences(
        _ dividends: [DividendForecastPayment],
        from: Date,
        through: Date
    ) -> [(date: Date, amount: Int, title: String, forecastID: UUID)] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: from)
        let end = calendar.startOfDay(for: through)
        return dividends
            .filter { calendar.startOfDay(for: $0.date) >= start && calendar.startOfDay(for: $0.date) <= end }
            .compactMap { item in
                UUID(uuidString: item.key).map { (item.date, item.cents, item.name, $0) }
            }
    }

    /// The payments of the active income forecasts between two days.
    ///
    /// - Parameters:
    ///   - forecasts: All income forecasts.
    ///   - from: The first day counted.
    ///   - through: The last day counted.
    /// - Returns: Each payment with its date, absolute amount, name, and forecast.
    static func incomeOccurrences(
        forecasts: [IncomeForecast],
        from: Date,
        through: Date
    ) -> [(date: Date, amount: Int, title: String, forecastID: UUID)] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: from)
        let end = calendar.startOfDay(for: through)
        return forecasts.filter(\.isActive).flatMap { forecast in
            paymentDates(of: forecast, from: start, through: end).map { date in
                (date: date, amount: abs(forecast.amountCents), title: forecast.name, forecastID: forecast.id)
            }
        }
    }

    /// The pay dates of one income forecast between two day starts, never before its first payment.
    static func paymentDates(of forecast: IncomeForecast, from start: Date, through end: Date) -> [Date] {
        let calendar = Calendar.current
        let first = calendar.startOfDay(for: forecast.firstPaymentDate)
        return CalendarService.nextOccurrences(
            firstDate: forecast.firstPaymentDate,
            cadence: forecast.cadence,
            rule: forecast.dueRule,
            day: forecast.dayOfMonth,
            endDate: forecast.endPaymentDate,
            through: endOfDay(end)
        )
        .filter { date in
            let day = calendar.startOfDay(for: date)
            return day >= start && day <= end && day >= first
        }
    }

    /// Builds the forecast lines of a period.
    static func eventLines(
        period: ForecastPeriod,
        entries: [LedgerEntry],
        accounts: [Account],
        fixedCosts: [FixedCost],
        forecasts: [IncomeForecast],
        shopping: [ShoppingItem],
        dividends: [DividendForecastPayment] = []
    ) -> [ForecastLine] {
        let start = Calendar.current.startOfDay(for: period.start)
        let end = endOfDay(period.end)
        let periodEntries = entries.filter {
            guard $0.date >= start, $0.date <= end else { return false }
            if $0.kind == .expense { return true }
            if $0.kind == .income { return !BookingClassification.isRefund($0) }
            return false
        }
        // The order of the parts matters: the sort keeps it for lines of the same day and title.
        let lines = bookedLines(periodEntries, entries: entries)
            + plannedIncomeLines(period: period, booked: periodEntries, forecasts: forecasts, dividends: dividends)
            + openFixedLines(period: period, fixedCosts: fixedCosts, entries: entries)
            + plannedShoppingLines(period: period, shopping: shopping, entries: entries)
            + depotTransferLines(from: start, through: end, entries: entries, accounts: accounts)
        return lines.sorted {
            $0.date == $1.date ? $0.title < $1.title : $0.date < $1.date
        }
    }

    /// Lines of booked income and of expenses with the part refunds leave counted.
    static func bookedLines(_ periodEntries: [LedgerEntry], entries: [LedgerEntry]) -> [ForecastLine] {
        periodEntries.compactMap { entry in
            let amount: Int
            if entry.kind == .expense {
                let counted = RefundLinkStore.countedExpenseCents(of: entry, entries: entries)
                guard counted > 0 else { return nil }
                amount = -counted
            } else {
                amount = abs(entry.amountCents)
            }
            return ForecastLine(id: entry.id.uuidString, date: entry.date, title: entry.title, amountCents: amount)
        }
    }

    /// Lines of expected income and dividends on days without booked income.
    static func plannedIncomeLines(
        period: ForecastPeriod, booked: [LedgerEntry], forecasts: [IncomeForecast], dividends: [DividendForecastPayment]
    ) -> [ForecastLine] {
        let calendar = Calendar.current
        let bookedIncomeDays = Set(booked.filter { $0.kind == .income }.map { calendar.startOfDay(for: $0.date) })
        let items = incomeOccurrences(forecasts: forecasts, from: period.start, through: period.end)
            + dividendOccurrences(dividends, from: period.start, through: period.end)
        return items.compactMap { item in
            let day = calendar.startOfDay(for: item.date)
            if bookedIncomeDays.contains(day) { return nil }
            return ForecastLine(
                id: "income-\(item.forecastID.uuidString)-\(day.dayKey)", date: item.date, title: item.title, amountCents: item.amount
            )
        }
    }

    /// Lines of fixed-cost charges that no booking pays yet.
    static func openFixedLines(period: ForecastPeriod, fixedCosts: [FixedCost], entries: [LedgerEntry]) -> [ForecastLine] {
        fixedOccurrences(costs: fixedCosts, from: period.start, through: period.end)
            .filter { matchingExpense($0, entries: entries) == nil }
            .map { item in
                let day = Calendar.current.startOfDay(for: item.date)
                return ForecastLine(
                    id: "fixed-\(item.costID.uuidString)-\(day.dayKey)", date: item.date, title: item.title, amountCents: -item.amount
                )
            }
    }

    /// Lines of shopping planned in the period and neither bought nor booked yet.
    static func plannedShoppingLines(period: ForecastPeriod, shopping: [ShoppingItem], entries: [LedgerEntry]) -> [ForecastLine] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: period.start)
        let last = calendar.startOfDay(for: period.end)
        return shopping.compactMap { item in
            guard let planned = item.plannedDate else { return nil }
            let day = calendar.startOfDay(for: planned)
            guard day >= start, day <= last else { return nil }
            if item.isPurchased || !shoppingBookings(for: item.id, entries: entries, period: period).isEmpty { return nil }
            return ForecastLine(id: "bias-\(item.id.uuidString)", date: planned, title: item.name, amountCents: -abs(item.amountCents))
        }
    }

    /// Lines of transfers into or out of the depot: money in is an expense, money out income.
    static func depotTransferLines(from start: Date, through end: Date, entries: [LedgerEntry], accounts: [Account]) -> [ForecastLine] {
        let portfolioIDs = Set(accounts.filter { $0.kind == .portfolio }.map(\.id))
        return entries.compactMap { entry in
            guard entry.kind == .transfer, entry.date >= start, entry.date <= end else { return nil }
            let fromPortfolio = entry.fromAccountID.map { portfolioIDs.contains($0) } ?? false
            let toPortfolio = entry.toAccountID.map { portfolioIDs.contains($0) } ?? false
            guard fromPortfolio != toPortfolio else { return nil }
            return ForecastLine(
                id: entry.id.uuidString, date: entry.date, title: entry.title,
                amountCents: toPortfolio ? -abs(entry.amountCents) : abs(entry.amountCents)
            )
        }
    }
}
