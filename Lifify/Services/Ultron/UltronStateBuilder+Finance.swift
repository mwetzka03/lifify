import Foundation
import LififyCore
import LififyFinance
import SwiftData

/// The money areas of the state.
extension UltronStateBuilder {
    /// The account names, kept unique.
    var accountNames: [UUID: String] {
        Self.uniqueNames(accounts.sorted { $0.createdAt < $1.createdAt }.map { ($0.id, clean($0.name)) })
    }

    /// The names of the variable budgets, kept unique.
    var budgetNames: [UUID: String] {
        Self.uniqueNames(budgets.map { ($0.id, clean($0.name)) })
    }

    /// Bookings of the last 24 months.
    ///
    /// An expense or income carries `amount`. A move between own accounts, a portfolio trade, and a balance
    /// correction carry `moved` instead, so sums of `amount` stay right.
    func bookingsArea() -> UltronArea {
        let names = accountNames
        let budgetNames = budgetNames
        let cutoff = calendar.date(byAdding: .month, value: -24, to: input.now) ?? .distantPast
        let rows = entries.filter { $0.date >= cutoff }
            .sorted { $0.date == $1.date ? $0.createdAt < $1.createdAt : $0.date < $1.date }
            .flatMap { bookingRows($0, accountNames: names, budgetNames: budgetNames) }
        return UltronArea(about: Strings.General.ultronAboutBookings, protect: "names", visible: ["kind", "category"], rows: rows)
    }

    /// The rows of one booking: one row, or one per budget share of a split expense.
    private func bookingRows(_ entry: LedgerEntry, accountNames: [UUID: String], budgetNames: [UUID: String]) -> [[String: JSONValue]] {
        let category = BookingClassification.category(of: entry, accounts: accounts, viewedAccountID: nil)
        let movesMoney = entry.kind == .transfer || entry.kind == .adjustment
        let fixed = entry.fixedCostID.flatMap { id in fixedCostsByID[id]?.name }
        let base: [String: JSONValue] = Self.row([
            "id": .string(entry.id.uuidString),
            "date": .string(Self.day(entry.date, calendar: calendar)),
            "title": .string(clean(entry.title)),
            "kind": .string(entry.kind.rawValue),
            "account": (entry.accountID ?? entry.fromAccountID).flatMap { accountNames[$0] }.map { .string($0) },
            "to_account": entry.toAccountID.flatMap { accountNames[$0] }.map { .string($0) },
            "fixed_cost": fixed.map { .string(clean($0)) }
        ])
        if movesMoney || category.usesTwoAccounts {
            return [base.merging(["moved": Self.euro(abs(entry.amountCents))]) { $1 }]
        }
        let shares = entry.kind == .expense ? VariableShares.shares(of: entry, splits: splits) : []
        guard shares.count > 1 else {
            let label = shares.first.flatMap { budgetNames[$0.targetID] } ?? category.label
            let amount = BookingClassification.signedAmount(of: entry, category: category, viewedAccountID: nil)
            return [base.merging(["amount": Self.euro(amount), "category": .string(label)]) { $1 }]
        }
        return shares.map { share in
            base.merging([
                "amount": Self.euro(-abs(share.amount)),
                "category": .string(budgetNames[share.targetID] ?? category.label),
                "split": .bool(true)
            ]) { $1 }
        }
    }

    /// The fixed costs by id.
    private var fixedCostsByID: [UUID: FixedCost] {
        Dictionary(((try? context.fetch(FetchDescriptor<FixedCost>())) ?? []).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// The budgets of the current month and the pools of the current period.
    func budgetsArea() -> UltronArea {
        let monthKey = input.now.monthKey
        let names = budgetNames
        var rows = budgets.map { budget -> [String: JSONValue] in
            let spent = FinanceService.variableSpent(budgetID: budget.id, monthKey: monthKey, entries: entries, splits: splits)
            return Self.row([
                "name": .string(names[budget.id] ?? ""),
                "monthly": Self.euro(budget.monthlyAmountCents),
                "spent": Self.euro(spent),
                "left": Self.euro(budget.monthlyAmountCents - spent)
            ])
        }
        let pools = ((try? context.fetch(FetchDescriptor<BudgetPool>())) ?? []).filter(\.isActive).sorted { $0.name < $1.name }
        let poolNames = Self.uniqueNames(pools.map { ($0.id, clean($0.name)) })
        rows += pools.map { pool in
            let key = CalendarService.periodKey(for: input.now, pool: pool)
            let spent = splits.filter { $0.kind == .budgetPool && $0.targetID == pool.id && $0.periodKey == key }.reduce(0) { $0 + abs($1.amountCents) }
            return Self.row([
                "name": .string(poolNames[pool.id] ?? ""),
                "monthly": Self.euro(pool.amountCents),
                "spent": Self.euro(spent),
                "left": Self.euro(pool.amountCents - spent)
            ])
        }
        return UltronArea(about: Strings.General.ultronAboutBudgets, protect: "names", visible: ["name"], rows: rows)
    }

    /// Fixed costs with their next open date.
    func fixedCostsArea() -> UltronArea {
        let costs = ((try? context.fetch(FetchDescriptor<FixedCost>())) ?? []).sorted { $0.name < $1.name }
        let rows = costs.map { cost in
            Self.row([
                "name": .string(clean(cost.name)),
                "amount": Self.euro(-abs(cost.amountCents)),
                "cadence": .string(cost.cadenceRaw),
                "next_date": FinanceService.nextChargeDate(for: cost, entries: entries).map { .string(Self.day($0, calendar: calendar)) },
                "active": .bool(cost.isActive)
            ])
        }
        return UltronArea(about: Strings.General.ultronAboutFixedCosts, protect: "names", visible: ["cadence"], rows: rows)
    }

    /// The income still expected in this period.
    func expectedIncomeArea() -> UltronArea {
        let lines = HomeBudget.current(context: context, now: input.now).forecastLines
        let rows = lines.map { line in
            Self.row([
                "name": .string(clean(line.title)),
                "amount": Self.euro(line.cents),
                "date": line.date.map { .string(Self.day($0, calendar: calendar)) }
            ])
        }
        return UltronArea(about: Strings.General.ultronAboutExpectedIncome, protect: "names", rows: rows)
    }

    /// Accounts with their balance. Ultron asks before a model reads it.
    func accountsArea() -> UltronArea {
        let names = accountNames
        let rows = accounts.sorted { $0.createdAt < $1.createdAt }.map { account in
            Self.row([
                "name": .string(names[account.id] ?? ""),
                "type": .string(account.kindRaw),
                "amount": Self.euro(FinanceService.balance(for: account, entries: entries, holdings: holdings))
            ])
        }
        return UltronArea(about: Strings.General.ultronAboutAccounts, ask: true, protect: "names", visible: ["type"], rows: rows)
    }

    /// Depot holdings. Ultron asks before a model reads it.
    func portfolioArea() -> UltronArea {
        let rows = holdings.sorted { $0.name < $1.name }.map { holding in
            Self.row([
                "name": .string(clean(holding.name)),
                "symbol": .string(clean(holding.symbol)),
                "quantity": .number(holding.quantity),
                "buy_price": Self.euro(holding.purchasePriceCents),
                "price": Self.euro(holding.currentPriceCents),
                "amount": Self.euro(Int((Double(holding.currentPriceCents) * holding.quantity).rounded()))
            ])
        }
        return UltronArea(about: Strings.General.ultronAboutPortfolio, ask: true, protect: "names", rows: rows)
    }

    /// The shopping list.
    func shoppingArea() -> UltronArea {
        let items = ((try? context.fetch(FetchDescriptor<ShoppingItem>())) ?? []).sorted { $0.createdAt < $1.createdAt }
        let rows = items.map { item in
            Self.row([
                "id": .string(item.id.uuidString),
                "title": .string(clean(item.name)),
                "date": item.plannedDate.map { .string(Self.day($0, calendar: calendar)) },
                "group": .string(clean(item.groupName)),
                "price": item.amountCents == 0 ? nil : Self.euro(item.amountCents),
                "bought": .bool(item.isPurchased)
            ])
        }
        return UltronArea(about: Strings.General.ultronAboutShopping, protect: "names", visible: ["group"], rows: rows)
    }

    /// Debts. The person is a placeholder; `amount` is positive when the person gets money.
    func debtsArea() -> UltronArea {
        let debts = ((try? context.fetch(FetchDescriptor<DebtEntry>())) ?? []).sorted { $0.date < $1.date }
        let rows = debts.map { debt in
            let owedToMe = debt.direction == .owedToMe
            return Self.row([
                "id": .string(debt.id.uuidString),
                "date": .string(Self.day(debt.date, calendar: calendar)),
                "person": .string(UltronPeople.label(for: debt.contactName, defaults: input.defaults)),
                "title": .string(clean(debt.title)),
                "amount": Self.euro(owedToMe ? abs(debt.amountCents) : -abs(debt.amountCents)),
                "direction": .string(owedToMe ? "owed_to_me" : "i_owe"),
                "settled": .bool(debt.isSettled)
            ])
        }
        return UltronArea(about: Strings.General.ultronAboutDebts, protect: "names", visible: ["person", "direction"], rows: rows)
    }

    /// Lines of shared expenses, per person.
    func sharedExpensesArea() -> UltronArea {
        let groups = (try? context.fetch(FetchDescriptor<ExpenseGroup>())) ?? []
        let lines = (try? context.fetch(FetchDescriptor<ExpenseGroupLine>())) ?? []
        let rows = lines.sorted { $0.sortOrder < $1.sortOrder }.compactMap { line -> [String: JSONValue]? in
            guard let group = groups.first(where: { $0.id == line.groupID }) else { return nil }
            return Self.row([
                "group": .string(clean(group.name)),
                "date": .string(Self.day(group.date, calendar: calendar)),
                "person": .string(UltronPeople.label(for: line.name, defaults: input.defaults)),
                "title": .string(clean(group.name)),
                "amount": Self.euro(line.amountCents)
            ])
        }.sorted { ($0["date"] ?? .null) == ($1["date"] ?? .null) ? false : "\($0["date"] ?? .null)" < "\($1["date"] ?? .null)" }
        return UltronArea(about: Strings.General.ultronAboutSharedExpenses, protect: "names", visible: ["person"], rows: rows)
    }
}
