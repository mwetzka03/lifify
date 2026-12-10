import Foundation
import LififyCore
import SwiftData

/// Calculates and repairs opening balances around an import.
@MainActor
public enum ImportBalance {
    public static let currentFingerprint = "saldo-korrektur"

    /// The opening balance that leads to the current balance after the rows.
    public static func openingCents(current: Int, rowAmounts: [Int]) -> Int {
        current - rowAmounts.reduce(0, +)
    }

    /// The correction between the entered and the calculated balance.
    public static func correctionCents(current: Int, computed: Int) -> Int {
        current - computed
    }

    /// The opening balance that fits the current balance and later bookings.
    public static func fittedOpeningCents(current: Int, laterEffect: Int) -> Int {
        current - laterEffect
    }

    /// Says whether a booking is the stored current-balance pin of an account.
    public static func isCurrentPin(_ entry: LedgerEntry, accountID: UUID) -> Bool {
        guard entry.accountID == accountID, entry.kind == .adjustment else { return false }
        if entry.importFingerprint == currentFingerprint { return true }
        return entry.notes.contains("Typ: Saldo-Korrektur")
    }

    /// First import: the opening on day one is current minus every later booking.
    /// Later import: skip old rows, then a Saldo-Korrektur from the last import.
    @discardableResult
    public static func fitToCurrent(
        account: Account,
        entries: inout [LedgerEntry],
        currentCents: Int,
        context: ModelContext
    ) -> LedgerEntry? {
        removeAbsolutePins(accountID: account.id, entries: &entries, context: context)
        let result: LedgerEntry?
        if BankImportCursor.currentCents(for: account.id) == nil {
            result = fitFirstOpening(account: account, entries: &entries, currentCents: currentCents, context: context)
        } else {
            result = insertDelta(account: account, entries: &entries, currentCents: currentCents, context: context)
        }
        return result
    }

    /// Rewrites the first opening so FinanceService live cash equals the entered stand.
    @discardableResult
    public static func fitFirstOpening(
        account: Account,
        entries: inout [LedgerEntry],
        currentCents: Int,
        context: ModelContext
    ) -> LedgerEntry? {
        let opening = firstOpening(accountID: account.id, in: entries) ?? makeOpening(
            account: account,
            entries: &entries,
            context: context
        )
        anchorOpening(opening, entries: &entries, context: context)
        let computed = FinanceService.currentBalance(for: account, entries: entries)
        opening.amountCents += currentCents - computed
        return opening
    }

    /// Turns a leftover today's pin into a fitted first-day opening.
    public static func adoptPinsIfNeeded(
        accounts: [Account],
        entries: inout [LedgerEntry],
        context: ModelContext
    ) -> [(accountID: UUID, currentCents: Int)] {
        var changed: [(accountID: UUID, currentCents: Int)] = []
        for account in accounts where account.kind != .portfolio && account.kind != .savingsGroup {
            guard !isTradeRepublicChecking(account, entries: entries) else { continue }
            guard let pin = entries.filter({ isCurrentPin($0, accountID: account.id) }).max(by: { $0.createdAt < $1.createdAt }) else {
                continue
            }
            let current = pin.amountCents
            removeAbsolutePins(accountID: account.id, entries: &entries, context: context)
            _ = fitFirstOpening(account: account, entries: &entries, currentCents: current, context: context)
            changed.append((account.id, current))
        }
        return changed
    }

    /// Same-day bookings must sit after the opening, or Endsaldo and live cash diverge.
    public static func repairOpeningAnchors(
        accounts: [Account],
        entries: inout [LedgerEntry],
        context: ModelContext
    ) -> Bool {
        var changed = false
        for account in accounts where account.kind != .portfolio && account.kind != .savingsGroup {
            guard !isTradeRepublicChecking(account, entries: entries) else { continue }
            guard let opening = firstOpening(accountID: account.id, in: entries) else { continue }
            if anchorOpening(opening, entries: &entries, context: context) {
                changed = true
            }
        }
        return changed
    }

    /// Absolute pin of a stand read live, dated at the moment of reading.
    ///
    /// The stand already contains everything booked before that moment, so only later bookings
    /// may change it. A pin at midnight counted the same day's trades a second time.
    @discardableResult
    public static func correction(
        account: Account,
        entries: inout [LedgerEntry],
        currentCents: Int,
        date: Date,
        context: ModelContext
    ) -> LedgerEntry? {
        let stale = entries.filter { isCurrentPin($0, accountID: account.id) }
        if let existing = stale.max(by: { $0.createdAt < $1.createdAt }) {
            for entry in stale where entry.id != existing.id {
                context.delete(entry)
            }
            entries.removeAll { isCurrentPin($0, accountID: account.id) && $0.id != existing.id }
            repin(existing, to: currentCents, on: date, accountID: account.id)
            return existing
        }
        let entry = LedgerEntry(
            date: date,
            title: L("Saldo-Korrektur", "Balance adjustment"),
            notes: "Typ: Saldo-Korrektur",
            amountCents: currentCents,
            kind: .adjustment,
            accountID: account.id,
            importFingerprint: currentFingerprint
        )
        context.insert(entry)
        entries.append(entry)
        return entry
    }

    /// Turns a kept pin into the current balance correction of an account.
    private static func repin(_ pin: LedgerEntry, to cents: Int, on date: Date, accountID: UUID) {
        pin.date = date
        pin.amountCents = cents
        pin.kind = .adjustment
        pin.title = L("Saldo-Korrektur", "Balance adjustment")
        pin.notes = "Typ: Saldo-Korrektur"
        pin.importFingerprint = currentFingerprint
        pin.accountID = accountID
    }

    /// Removes older current-balance pins of an account.
    private static func removeAbsolutePins(
        accountID: UUID,
        entries: inout [LedgerEntry],
        context: ModelContext
    ) {
        let stale = entries.filter { isCurrentPin($0, accountID: accountID) }
        for entry in stale {
            context.delete(entry)
        }
        entries.removeAll { isCurrentPin($0, accountID: accountID) }
    }

    /// Finds the account's earliest opening balance.
    private static func firstOpening(accountID: UUID, in entries: [LedgerEntry]) -> LedgerEntry? {
        entries
            .filter { $0.kind == .adjustment && $0.accountID == accountID && !isCurrentPin($0, accountID: accountID) }
            .sorted { lhs, rhs in
                lhs.date == rhs.date ? lhs.createdAt < rhs.createdAt : lhs.date < rhs.date
            }
            .first
    }

    /// Moves each touched account's opening back before newly imported older bookings.
    ///
    /// The opening drops by exactly what those bookings add, so every later balance and today's
    /// stand stay the same. Bookings after the opening are not affected.
    ///
    /// - Parameters:
    ///   - inserted: The bookings this import added.
    ///   - accounts: All accounts.
    ///   - entries: The ledger, already containing the new bookings.
    ///   - context: The database context.
    /// - Returns: Whether an opening moved.
    @discardableResult
    public static func moveOpeningsBack(
        before inserted: [LedgerEntry],
        accounts: [Account],
        entries: inout [LedgerEntry],
        context: ModelContext
    ) -> Bool {
        var moved = false
        for account in accounts where account.kind != .portfolio && account.kind != .savingsGroup {
            guard let opening = firstOpening(accountID: account.id, in: entries) else { continue }
            let start = Calendar.current.startOfDay(for: opening.date)
            let older = inserted.filter { entry in
                entry.date < start && entry.kind != .adjustment
                    && (entry.accountID == account.id || entry.fromAccountID == account.id || entry.toAccountID == account.id)
            }
            guard let earliest = older.map(\.date).min() else { continue }
            let olderIDs = Set(older.map(\.id))
            let day = Calendar.current.startOfDay(for: earliest)
            // The balance starts at the opening, so it moves first and then both sums see the older bookings.
            opening.date = day
            opening.createdAt = day
            let effect = FinanceService.currentBalance(for: account, entries: entries)
                - FinanceService.currentBalance(for: account, entries: entries.filter { !olderIDs.contains($0.id) })
            opening.amountCents -= effect
            moved = true
        }
        return moved
    }

    /// Creates an opening balance booking.
    private static func makeOpening(
        account: Account,
        entries: inout [LedgerEntry],
        context: ModelContext
    ) -> LedgerEntry {
        let first = entries
            .filter { $0.accountID == account.id || $0.fromAccountID == account.id || $0.toAccountID == account.id }
            .map(\.date)
            .min() ?? FinanceClock.now
        let day = Calendar.current.startOfDay(for: first)
        let opening = LedgerEntry(
            date: day,
            title: L("Eröffnungssaldo", "Opening balance"),
            amountCents: 0,
            kind: .adjustment,
            accountID: account.id,
            createdAt: day
        )
        context.insert(opening)
        entries.append(opening)
        return opening
    }

    /// Inserts a correction booking.
    private static func insertDelta(
        account: Account,
        entries: inout [LedgerEntry],
        currentCents: Int,
        context: ModelContext
    ) -> LedgerEntry? {
        let computed = FinanceService.currentBalance(for: account, entries: entries)
        let delta = correctionCents(current: currentCents, computed: computed)
        guard delta != 0 else { return nil }
        let last = BankImportCursor.date(for: account.id) ?? FinanceClock.now
        let entry = LedgerEntry(
            date: Calendar.current.startOfDay(for: last),
            title: L("Saldo-Korrektur", "Balance adjustment"),
            notes: "Typ: Saldo-Korrektur",
            amountCents: delta,
            kind: delta >= 0 ? .income : .expense,
            accountID: account.id
        )
        context.insert(entry)
        entries.append(entry)
        return entry
    }

    /// Moves an opening balance so the account reaches the entered amount.
    @discardableResult
    private static func anchorOpening(
        _ opening: LedgerEntry,
        entries: inout [LedgerEntry],
        context: ModelContext
    ) -> Bool {
        let day = Calendar.current.startOfDay(for: opening.date)
        var changed = opening.date != day || opening.createdAt != day
        // Writing only on a change keeps an untouched store free of pending changes.
        if opening.date != day { opening.date = day }
        if opening.createdAt != day { opening.createdAt = day }
        let extras = entries.filter {
            $0.id != opening.id
                && $0.kind == .adjustment
                && $0.accountID == opening.accountID
                && isOpeningTitle($0)
        }
        for extra in extras {
            context.delete(extra)
            changed = true
        }
        if !extras.isEmpty {
            let ids = Set(extras.map(\.id))
            entries.removeAll { ids.contains($0.id) }
        }
        return changed
    }

    /// Says whether the booking is titled as an opening balance.
    private static func isOpeningTitle(_ entry: LedgerEntry) -> Bool {
        entry.title == L("Eröffnungssaldo", "Opening balance")
            || entry.title == L("Startsaldo", "Opening balance")
            || entry.title == "Eröffnungssaldo"
            || entry.title == "Startsaldo"
            || entry.title == "Opening balance"
    }

    /// Says whether the account holds Trade Republic bookings.
    private static func isTradeRepublicChecking(_ account: Account, entries: [LedgerEntry]) -> Bool {
        entries.contains {
            $0.accountID == account.id
                && ($0.importFingerprint == TradeRepublicTimeline.openingBalanceFingerprint
                    || $0.importFingerprint == "tr-startsaldo")
        }
    }
}
