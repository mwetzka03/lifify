import Foundation
import LififyCore

/// The core finance calculations.
@MainActor
public enum FinanceService {
    /// Calculates an account's balance.
    public static func balance(
        for account: Account,
        entries: [LedgerEntry],
        holdings: [PortfolioHolding],
        through date: Date = .distantFuture
    ) -> Int {
        if account.kind == .portfolio {
            return holdings
                .filter { $0.accountID == account.id }
                .reduce(0) { $0 + Int((Double($1.currentPriceCents) * $1.quantity).rounded()) }
        }

        let relevant = entries.filter { $0.date <= date }
        let anchor = lastAdjustment(of: account, in: relevant)
        var value = anchor?.amountCents ?? 0
        for entry in relevant where isAfter(entry, anchor: anchor) {
            value += effect(of: entry, on: account.id)
        }
        return value
    }

    /// The latest balance correction of an account, which every later booking builds on.
    static func lastAdjustment(of account: Account, in entries: [LedgerEntry]) -> LedgerEntry? {
        entries
            .filter { $0.kind == .adjustment && $0.accountID == account.id }
            .sorted { lhs, rhs in lhs.date == rhs.date ? lhs.createdAt < rhs.createdAt : lhs.date < rhs.date }
            .last
    }

    /// How a booking changes an account's balance: its amount on its own account, the absolute
    /// amount out of or into the account of a transfer, nothing for a correction.
    static func effect(of entry: LedgerEntry, on accountID: UUID) -> Int {
        switch entry.kind {
        case .income, .expense:
            return entry.accountID == accountID ? entry.amountCents : 0
        case .transfer:
            var change = 0
            if entry.fromAccountID == accountID { change -= abs(entry.amountCents) }
            if entry.toAccountID == accountID { change += abs(entry.amountCents) }
            return change
        case .adjustment:
            return 0
        }
    }

    /// Sums the balances of the accounts.
    public static func totalBalance(
        accounts: [Account],
        entries: [LedgerEntry],
        holdings: [PortfolioHolding],
        liquidOnly: Bool = false
    ) -> Int {
        accounts
            .filter { $0.kind != .savingsGroup && (!liquidOnly || $0.isLiquid) }
            .reduce(0) { $0 + balance(for: $1, entries: entries, holdings: holdings) }
    }

    /// Sums what was spent from a budget in a period.
    public static func variableSpent(
        budgetID: UUID,
        from: Date,
        through: Date,
        entries: [LedgerEntry],
        splits: [TransactionSplit],
        accountID: UUID? = nil
    ) -> Int {
        let start = Calendar.current.startOfDay(for: from)
        let end = endOfDay(through)
        guard end >= start else { return 0 }
        let splitIDs = Set(
            splits
                .filter { $0.kind == .variableBudget && $0.targetID == budgetID }
                .map(\.transactionID)
        )
        let direct = entries
            .filter { entry in
                guard countsTowardVariable(entry, budgetID: budgetID), !splitIDs.contains(entry.id) else { return false }
                guard entry.date >= start, entry.date <= end else { return false }
                return entryTouches(entry, accountID: accountID)
            }
            .reduce(0) { $0 + countedSlice($1, entries: entries, amount: $1.amountCents) }
        return direct + splitSpent(budgetID: budgetID, from: start, through: end, entries: entries, splits: splits, accountID: accountID)
    }

    /// Sums the split parts of bookings that go to a budget between two moments.
    static func splitSpent(
        budgetID: UUID, from start: Date, through end: Date,
        entries: [LedgerEntry], splits: [TransactionSplit], accountID: UUID?
    ) -> Int {
        splits
            .filter { item in
                guard item.kind == .variableBudget, item.targetID == budgetID else { return false }
                guard let entry = entries.first(where: { $0.id == item.transactionID }) else { return false }
                guard entry.date >= start, entry.date <= end else { return false }
                return entryTouches(entry, accountID: accountID)
            }
            .reduce(0) { total, item in
                guard let entry = entries.first(where: { $0.id == item.transactionID }) else { return total }
                return total + countedSlice(entry, entries: entries, amount: item.amountCents)
            }
    }

    /// Sums what was spent from a budget, based on stored bookings.
    public static func variableSpent(
        budgetID: UUID,
        monthKey: String,
        entries: [LedgerEntry],
        splits: [TransactionSplit]
    ) -> Int {
        let split = splits
            .filter { $0.kind == .variableBudget && $0.targetID == budgetID && $0.periodKey == monthKey }
            .reduce(0) { total, item in
                guard let entry = entries.first(where: { $0.id == item.transactionID }) else { return total + abs(item.amountCents) }
                return total + countedSlice(entry, entries: entries, amount: item.amountCents)
            }
        let splitTransactionIDs = Set(splits.filter { $0.kind == .variableBudget }.map(\.transactionID))
        let directWithoutSplit = entries
            // The budget check comes first: it is a plain comparison, while the month key formats a date.
            .filter { $0.variableBudgetID == budgetID && !splitTransactionIDs.contains($0.id) && $0.date.monthKey == monthKey }
            .reduce(0) { $0 + countedSlice($1, entries: entries, amount: $1.amountCents) }
        return directWithoutSplit + split
    }

    /// Sums what was spent from a pool in a period.
    public static func poolSpent(
        pool: BudgetPool,
        periodKey: String,
        splits: [TransactionSplit]
    ) -> Int {
        splits
            .filter {
                $0.kind == .budgetPool
                    && $0.targetID == pool.id
                    && CalendarService.splitCounts(in: periodKey, splitKey: $0.periodKey, pool: pool)
            }
            .reduce(0) { $0 + $1.amountCents }
    }

    /// Calculates what a pool carries into a period.
    public static func poolCarry(
        pool: BudgetPool,
        currentPeriodKey: String,
        splits: [TransactionSplit]
    ) -> Int {
        guard pool.isScalable else { return 0 }
        let keys = CalendarService.periodKeys(from: pool.createdAt, through: FinanceClock.now, pool: pool)
        var carry = 0
        for key in keys {
            if key == currentPeriodKey { return carry }
            carry = pool.amountCents + carry - poolSpent(pool: pool, periodKey: key, splits: splits)
        }
        return carry
    }

    /// Says whether a booking comes after the opening anchor.
    static func isAfter(_ entry: LedgerEntry, anchor: LedgerEntry?) -> Bool {
        guard let anchor else { return entry.kind != .adjustment }
        if entry.date != anchor.date { return entry.date > anchor.date }
        return entry.createdAt > anchor.createdAt
    }

    /// Calculates the liquid cash of the accounts.
    public static func cashBalance(
        accounts: [Account],
        entries: [LedgerEntry],
        through date: Date
    ) -> Int {
        accounts
            .filter { $0.kind != .savingsGroup && $0.kind != .portfolio }
            .reduce(0) { $0 + balance(for: $1, entries: entries, holdings: [], through: date) }
    }

    /// Cash on this account at the end of today. The last adjustment is the stand.
    public static func currentBalance(
        for account: Account,
        entries: [LedgerEntry],
        holdings: [PortfolioHolding] = []
    ) -> Int {
        balance(for: account, entries: entries, holdings: holdings, through: endOfDay(FinanceClock.now))
    }

    /// Cash at the end of the previous period. An opening balance dated on the period
    /// start stays in, so a Startsaldo on that day is the opening figure. Other
    /// bookings on the first day do not. The stored current-balance pin of a bank import
    /// does not either: it is the stand at the end of its day and already holds that day's
    /// bookings (such as a salary), which the period counts itself.
    static func cashBalanceBeforePeriod(
        accounts: [Account],
        entries: [LedgerEntry],
        start: Date
    ) -> Int {
        let day = Calendar.current.startOfDay(for: start)
        let kept = entries.filter { entry in
            if entry.date < day { return true }
            guard entry.kind == .adjustment, Calendar.current.isDate(entry.date, inSameDayAs: day) else { return false }
            guard let accountID = entry.accountID else { return true }
            return !ImportBalance.isCurrentPin(entry, accountID: accountID)
        }
        return cashBalance(accounts: accounts, entries: kept, through: endOfDay(day))
    }

    /// Sums the savings plan executions in a range.
    public static func savingsPlanBookedCents(
        entries: [LedgerEntry],
        from: Date,
        through: Date,
        accountIDs: Set<UUID>?
    ) -> Int {
        let start = Calendar.current.startOfDay(for: from)
        let end = endOfDay(through)
        return entries.reduce(0) { total, entry in
            guard BookingClassification.isSavingsPlan(entry) else { return total }
            guard entry.date >= start, entry.date <= end else { return total }
            if let accountIDs {
                let touched = [entry.accountID, entry.fromAccountID, entry.toAccountID].compactMap { $0 }
                guard touched.contains(where: accountIDs.contains) else { return total }
            }
            return total + abs(entry.amountCents)
        }
    }

    /// Sums bookings of a kind in a range.
    static func signedSum(entries: [LedgerEntry], kind: LedgerKind, from: Date, through: Date) -> Int {
        let start = Calendar.current.startOfDay(for: from)
        let end = endOfDay(through)
        return entries
            .filter { $0.kind == kind && $0.date >= start && $0.date <= end }
            .reduce(0) { total, entry in
                if kind == .income, BookingClassification.isRefund(entry) { return total }
                if kind == .expense {
                    return total + RefundLinkStore.countedExpenseCents(of: entry, entries: entries)
                }
                return total + abs(entry.amountCents)
            }
    }

    /// A partial refund still counts its share of a variable assignment.
    static func countedSlice(_ entry: LedgerEntry, entries: [LedgerEntry], amount: Int) -> Int {
        let full = abs(entry.amountCents)
        guard full > 0 else { return 0 }
        let counted = RefundLinkStore.countedExpenseCents(of: entry, entries: entries)
        if counted >= full { return abs(amount) }
        return Int((Double(abs(amount)) * Double(counted) / Double(full)).rounded())
    }

    /// Sums spending of budgets in a period.
    static func variableSpent(
        in period: ForecastPeriod,
        budgets: [VariableBudget],
        entries: [LedgerEntry],
        splits: [TransactionSplit],
        through limit: Date
    ) -> Int {
        let start = Calendar.current.startOfDay(for: period.start)
        let end = min(endOfDay(period.end), endOfDay(limit))
        guard end >= start else { return 0 }
        let ids = Set(budgets.map(\.id))
        let splitIDs = Set(splits.filter { $0.kind == .variableBudget && ids.contains($0.targetID) }.map(\.transactionID))
        let direct = entries
            .filter { entry in
                guard !splitIDs.contains(entry.id), entry.date >= start, entry.date <= end else { return false }
                return ids.contains { countsTowardVariable(entry, budgetID: $0) }
            }
            .reduce(0) { $0 + abs($1.amountCents) }
        let split = splits
            .filter { split in
                guard split.kind == .variableBudget, ids.contains(split.targetID) else { return false }
                guard let entry = entries.first(where: { $0.id == split.transactionID }) else { return false }
                return entry.date >= start && entry.date <= end
            }
            .reduce(0) { $0 + abs($1.amountCents) }
        return direct + split
    }

    /// Applied uses the assigned booking amount. Planned stays the unchecked item amount.
    public static func shoppingBias(
        shopping: [ShoppingItem],
        entries: [LedgerEntry],
        period: ForecastPeriod
    ) -> (applied: Int, planned: Int) {
        let start = Calendar.current.startOfDay(for: period.start)
        let end = Calendar.current.startOfDay(for: period.end)
        var applied = 0
        var planned = 0
        for item in shopping {
            guard let plannedDate = item.plannedDate else { continue }
            let day = Calendar.current.startOfDay(for: plannedDate)
            guard day >= start, day <= end else { continue }
            if ForecastSkipStore.isSkipped(.shopping, id: item.id, on: day) { continue }
            let bookings = shoppingBookings(for: item.id, entries: entries, period: period)
            if item.isPurchased || !bookings.isEmpty {
                applied += bookings.isEmpty
                    ? abs(item.amountCents)
                    : bookings.reduce(0) { $0 + abs($1.amountCents) }
            } else {
                planned += abs(item.amountCents)
            }
        }
        return (applied, planned)
    }

    /// Lists the bookings of a shopping item.
    public static func shoppingBookings(for itemID: UUID, entries: [LedgerEntry], period: ForecastPeriod? = nil) -> [LedgerEntry] {
        entries.filter { entry in
            if let period, !period.contains(entry.date) { return false }
            if entry.shoppingItemID == itemID { return true }
            guard let link = ForecastPeriodLinkStore.link(for: entry.id) else { return false }
            return link.kind == .shopping && link.id == itemID
        }
        .sorted { $0.date > $1.date }
    }

    /// Says whether a booking counts toward a budget.
    static func countsTowardVariable(_ entry: LedgerEntry, budgetID: UUID) -> Bool {
        if entry.variableBudgetID == budgetID { return true }
        guard let link = ForecastPeriodLinkStore.link(for: entry.id) else { return false }
        return link.kind == .variable && link.id == budgetID
    }

    /// Says whether a booking touches the account.
    static func entryTouches(_ entry: LedgerEntry, accountID: UUID?) -> Bool {
        guard let accountID else { return true }
        return entry.accountID == accountID || entry.fromAccountID == accountID || entry.toAccountID == accountID
    }

    /// Returns the start of the next day.
    static func endOfDay(_ date: Date) -> Date {
        Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: date))?.addingTimeInterval(-1) ?? date
    }
}
