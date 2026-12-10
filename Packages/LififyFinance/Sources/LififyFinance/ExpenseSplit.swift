import Foundation
import LififyCore
import SwiftData

/// One person's share of an expense, kept as a debt owed to the person who paid.
public struct ExpenseShare: Equatable, Sendable {
    public let debtID: UUID
    public let entryID: UUID
    public let cents: Int
}

/// Splits an expense among people through the debts, and books their repayments.
///
/// A share is a debt "owed to me" linked to the expense (`LinkKind.splitShare`, key debt ID,
/// value `entryID|cents`). A repayment is a new income booking that is linked to the expense as a
/// refund and to the debt (`LinkKind.debtRepayment`, key repayment ID, value debt ID).
///
/// What the expense counts in budgets is: amount − refunds − open shares, where a share is open
/// for the part no repayment booking covers yet. A repayment moves its amount from the open share
/// to the refunds, so nothing counts twice. Settling a debt by hand (cash) leaves the share out
/// of the budget too, because it was never the person's own spending.
@MainActor
public enum ExpenseSplit {
    private static var cache: (revision: Int, shares: [UUID: [ExpenseShare]], repayments: [UUID: [UUID]])?

    /// The shares of an expense.
    public static func shares(of entryID: UUID) -> [ExpenseShare] {
        lookup().shares[entryID] ?? []
    }

    /// The share a debt stands for, if it came from a split.
    public static func share(ofDebt debtID: UUID) -> ExpenseShare? {
        LinkTable.map(.splitShare)[debtID.uuidString].flatMap { parse(debtID: debtID, value: $0) }
    }

    /// The repayment bookings of a debt that still exist.
    public static func repayments(ofDebt debtID: UUID, entries: [LedgerEntry]) -> [LedgerEntry] {
        let ids = Set(lookup().repayments[debtID] ?? [])
        guard !ids.isEmpty else { return [] }
        return entries.filter { ids.contains($0.id) }
    }

    /// What repayment bookings cover of a debt.
    public static func repaidCents(ofDebt debtID: UUID, entries: [LedgerEntry]) -> Int {
        repayments(ofDebt: debtID, entries: entries).reduce(0) { $0 + abs($1.amountCents) }
    }

    /// The part of an expense's shares that no repayment booking covers yet.
    public static func openShareCents(of entryID: UUID, entries: [LedgerEntry]) -> Int {
        shares(of: entryID).reduce(0) { total, share in
            total + max(0, share.cents - repaidCents(ofDebt: share.debtID, entries: entries))
        }
    }

    /// Splits an expense: one debt per person, owed to the payer.
    ///
    /// - Parameters:
    ///   - entry: The expense.
    ///   - people: Each person's name and share in cents.
    ///   - context: The database context.
    /// - Returns: The new debts, or none when a share is not positive or the shares exceed the amount.
    @discardableResult
    public static func split(_ entry: LedgerEntry, among people: [(name: String, cents: Int)], context: ModelContext) -> [DebtEntry] {
        let named = people.map { (name: $0.name.trimmingCharacters(in: .whitespacesAndNewlines), cents: $0.cents) }
        let total = named.reduce(0) { $0 + $1.cents } + shares(of: entry.id).reduce(0) { $0 + $1.cents }
        guard !named.isEmpty, named.allSatisfy({ $0.cents > 0 && !$0.name.isEmpty }), total <= abs(entry.amountCents) else { return [] }
        var links = LinkTable.map(.splitShare)
        let debts = named.map { person in
            let debt = DebtEntry(contactName: person.name, title: entry.title, amountCents: person.cents, direction: .owedToMe, date: entry.date)
            context.insert(debt)
            links[debt.id.uuidString] = "\(entry.id.uuidString)|\(person.cents)"
            return debt
        }
        try? context.save()
        LinkTable.replace(.splitShare, with: links)
        return debts
    }

    /// Books a repayment as a new income on the expense's account, links it to the expense as a
    /// refund and to the debt, and settles the debt once it is fully repaid.
    ///
    /// - Parameters:
    ///   - debt: The debt from a split.
    ///   - cents: The repaid amount; at most what is still open.
    ///   - date: The day of the repayment.
    ///   - entries: All bookings, to find the expense and earlier repayments.
    ///   - context: The database context.
    /// - Returns: The new booking, or `nil` when the debt has no split or nothing is open.
    @discardableResult
    public static func bookRepayment(of debt: DebtEntry, cents: Int, date: Date, entries: [LedgerEntry], context: ModelContext) -> LedgerEntry? {
        guard let share = share(ofDebt: debt.id), let expense = entries.first(where: { $0.id == share.entryID }) else { return nil }
        let open = share.cents - repaidCents(ofDebt: debt.id, entries: entries)
        let amount = min(cents, open)
        guard amount > 0 else { return nil }
        let repayment = LedgerEntry(
            date: date,
            title: "\(L("Rückzahlung", "Repayment")) \(debt.contactName): \(expense.title)",
            amountCents: amount,
            kind: .income,
            accountID: expense.accountID
        )
        context.insert(repayment)
        if amount == open { debt.isSettled = true }
        try? context.save()
        RefundLinkStore.link(refundID: repayment.id, to: expense.id)
        var links = LinkTable.map(.debtRepayment)
        links[repayment.id.uuidString] = debt.id.uuidString
        LinkTable.replace(.debtRepayment, with: links)
        return repayment
    }

    /// Equal shares of an amount for a number of other people, with the payer counted as one more
    /// person when `payerShares` is set. Cents that do not divide evenly stay with the payer.
    public static func equalShares(totalCents: Int, people: Int, payerShares: Bool) -> [Int] {
        guard people > 0 else { return [] }
        let each = abs(totalCents) / (people + (payerShares ? 1 : 0))
        return Array(repeating: each, count: people)
    }

    /// Removes the split link of a debt, for example when the debt is deleted.
    public static func removeShare(ofDebt debtID: UUID) {
        var links = LinkTable.map(.splitShare)
        guard links.removeValue(forKey: debtID.uuidString) != nil else { return }
        LinkTable.replace(.splitShare, with: links)
    }

    /// The shares by expense and the repayments by debt, rebuilt only after a link change.
    private static func lookup() -> (shares: [UUID: [ExpenseShare]], repayments: [UUID: [UUID]]) {
        let revision = LinkTable.revision
        if let cache, cache.revision == revision { return (cache.shares, cache.repayments) }
        var shares: [UUID: [ExpenseShare]] = [:]
        for (key, value) in LinkTable.map(.splitShare) {
            guard let debtID = UUID(uuidString: key), let share = parse(debtID: debtID, value: value) else { continue }
            shares[share.entryID, default: []].append(share)
        }
        var repayments: [UUID: [UUID]] = [:]
        for (key, value) in LinkTable.map(.debtRepayment) {
            guard let entryID = UUID(uuidString: key), let debtID = UUID(uuidString: value) else { continue }
            repayments[debtID, default: []].append(entryID)
        }
        cache = (revision, shares, repayments)
        return (shares, repayments)
    }

    /// Reads a stored `entryID|cents` value.
    private static func parse(debtID: UUID, value: String) -> ExpenseShare? {
        let parts = value.split(separator: "|")
        guard parts.count == 2, let entryID = UUID(uuidString: String(parts[0])), let cents = Int(parts[1]) else { return nil }
        return ExpenseShare(debtID: debtID, entryID: entryID, cents: cents)
    }
}
