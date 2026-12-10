import Foundation
import LififyCore

/// Decides which fixed costs apply to a view.
@MainActor
public enum FixedCostScope {
    /// Filters fixed costs by account and view.
    public static func applicable(
        costs: [FixedCost],
        account: Account?,
        showsDepot: Bool,
        includeHousehold: Bool
    ) -> [FixedCost] {
        if showsDepot { return [] }
        guard let account else { return costs }
        let savings = costs.filter { SavingsPlanFixedCosts.isSavingsCost($0) && $0.accountID == account.id }
        guard includeHousehold else { return savings }
        let household = costs.filter { !SavingsPlanFixedCosts.isSavingsCost($0) }
        var seen = Set(household.map(\.id))
        return household + savings.filter { seen.insert($0.id).inserted }
    }
}

/// Assigns variable budgets to accounts.
@MainActor
public enum VariableBudgetAccounts {
    /// Returns the stored accounts of a budget.
    public static func storedIDs(for budgetID: UUID) -> [UUID]? {
        let map = all()
        guard map.keys.contains(budgetID.uuidString) else { return nil }
        return map[budgetID.uuidString]
    }

    /// Stores the accounts of a budget.
    public static func set(_ ids: [UUID], for budgetID: UUID) {
        var map = all()
        if ids.isEmpty {
            map.removeValue(forKey: budgetID.uuidString)
        } else {
            map[budgetID.uuidString] = ids
        }
        save(map)
    }

    /// Removes the assignment of a budget.
    public static func remove(for budgetID: UUID) {
        var map = all()
        map.removeValue(forKey: budgetID.uuidString)
        save(map)
    }

    /// Adds a booking's account to a variable cost that is limited to other accounts, so an
    /// assignment by rule, which ignores accounts, also counts in that account's plan.
    ///
    /// - Parameters:
    ///   - accountID: The account of the assigned booking.
    ///   - budget: The variable cost.
    public static func include(_ accountID: UUID?, in budget: VariableBudget) {
        guard let accountID else { return }
        if let stored = storedIDs(for: budget.id), !stored.isEmpty {
            if !stored.contains(accountID) { set(stored + [accountID], for: budget.id) }
        } else if storedIDs(for: budget.id) == nil, let single = budget.accountID, single != accountID {
            set([single, accountID], for: budget.id)
            budget.accountID = nil
        }
    }

    /// Chosen cash accounts. An empty result means every cash account.
    public static func targets(for budget: VariableBudget, cashAccountIDs: [UUID]) -> [UUID] {
        if let stored = storedIDs(for: budget.id) {
            let kept = stored.filter { cashAccountIDs.contains($0) }
            if !kept.isEmpty { return cashAccountIDs.filter { kept.contains($0) } }
        }
        if storedIDs(for: budget.id) == nil, let id = budget.accountID, cashAccountIDs.contains(id) {
            return [id]
        }
        return cashAccountIDs
    }

    /// Sums the budgets' plan for an account.
    public static func planCents(
        budgets: [VariableBudget],
        scopedAccountIDs: Set<UUID>?,
        cashAccountIDs: [UUID]
    ) -> Int {
        budgets.reduce(0) { partial, budget in
            partial + planCents(budget: budget, scopedAccountIDs: scopedAccountIDs, cashAccountIDs: cashAccountIDs)
        }
    }

    /// Returns one budget's plan for an account.
    public static func planCents(
        budget: VariableBudget,
        scopedAccountIDs: Set<UUID>?,
        cashAccountIDs: [UUID]
    ) -> Int {
        let total = abs(budget.monthlyAmountCents)
        guard let scopedAccountIDs else { return total }
        let chosen = targets(for: budget, cashAccountIDs: cashAccountIDs)
        return scopedAccountIDs.reduce(0) { partial, id in
            partial + share(total: total, accountID: id, targets: chosen)
        }
    }

    /// Splits a total evenly, and gives the remainder to the first accounts.
    public static func share(total: Int, accountID: UUID, targets: [UUID]) -> Int {
        guard let index = targets.firstIndex(of: accountID), !targets.isEmpty else { return 0 }
        let base = total / targets.count
        let remainder = total % targets.count
        return base + (index < remainder ? 1 : 0)
    }

    /// Hashes the assignments, so views notice a change.
    public static func fingerprint() -> Int {
        var hasher = Hasher()
        for pair in all().sorted(by: { $0.key < $1.key }) {
            hasher.combine(pair.key)
            for id in pair.value {
                hasher.combine(id)
            }
        }
        return hasher.finalize()
    }

    /// Removes all assignments.
    public static func reset() {
        LinkTable.clear(.budgetAccounts)
    }

    /// Reads the assignments.
    private static func all() -> [String: [UUID]] {
        LinkTable.map(.budgetAccounts).mapValues { raw in
            raw.split(separator: ",").compactMap { UUID(uuidString: String($0)) }
        }
    }

    /// Writes the assignments.
    private static func save(_ map: [String: [UUID]]) {
        LinkTable.replace(.budgetAccounts, with: map.mapValues { ids in
            ids.map(\.uuidString).joined(separator: ",")
        })
    }
}
