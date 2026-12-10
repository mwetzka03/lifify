import Foundation
import LififyCore
import SwiftData

/// Transfers between own accounts found in an import: the other account, the booking, and its mirror.
extension BankImportApplier {
    /// Finds the person's own account on the other side of a row.
    static func counterpartyAccount(
        for row: ImportedTransaction,
        checking: Account,
        accounts: [Account]
    ) -> Account? {
        guard row.trade == nil else { return nil }
        let raw = row.amountCents >= 0 ? row.senderIBAN : row.recipientIBAN
        let iban = normalizedIBAN(raw)
        let own = normalizedIBAN(checking.iban)
        guard !iban.isEmpty, iban != own else { return nil }
        return accounts.first { account in
            account.id != checking.id
                && account.kind != .portfolio
                && account.kind != .savingsGroup
                && normalizedIBAN(account.iban) == iban
        }
    }

    /// Normalizes an IBAN for comparison.
    static func normalizedIBAN(_ value: String) -> String {
        value.replacingOccurrences(of: " ", with: "").uppercased()
    }

    /// Says whether the transfer is already booked.
    static func transferExists(
        on date: Date,
        amount: Int,
        first: UUID,
        second: UUID,
        entries: [LedgerEntry]
    ) -> Bool {
        existingTransfer(
            on: date,
            amount: amount,
            first: first,
            second: second,
            entries: entries,
            windowDays: ownAccountWindowDays
        ) != nil
    }

    /// Turns a booking into a transfer between two own accounts.
    static func bookTransfer(
        _ entry: LedgerEntry,
        row: ImportedTransaction,
        checkingID: UUID,
        otherID: UUID,
        entries: inout [LedgerEntry]
    ) {
        if transferExists(on: row.date, amount: row.amountCents, first: checkingID, second: otherID, entries: entries) {
            return
        }
        entry.kind = .transfer
        entry.accountID = nil
        entry.amountCents = abs(row.amountCents)
        if row.amountCents >= 0 {
            entry.fromAccountID = otherID
            entry.toAccountID = checkingID
        } else {
            entry.fromAccountID = checkingID
            entry.toAccountID = otherID
        }
    }

    /// Removes the mirrored row of a transfer.
    @discardableResult
    static func removeMirror(
        of row: ImportedTransaction,
        on accountID: UUID,
        checking: Account,
        entries: inout [LedgerEntry],
        context: ModelContext,
        windowDays: Int = 0
    ) -> Date? {
        let counterparty = normalizedIBAN(row.amountCents >= 0 ? row.senderIBAN : row.recipientIBAN)
        let markers = [counterparty, normalizedIBAN(checking.iban)].filter { !$0.isEmpty }
        guard !markers.isEmpty else { return nil }
        guard let mirror = entries.first(where: { entry in
            guard entry.accountID == accountID else { return false }
            guard entry.kind == .income || entry.kind == .expense else { return false }
            guard abs(entry.amountCents) == abs(row.amountCents) else { return false }
            guard withinDays(entry.date, of: row.date, days: windowDays) else { return false }
            let haystack = normalizedIBAN(entry.notes + " " + entry.title)
            return markers.contains { haystack.contains($0) }
        }) else { return nil }
        let date = mirror.date
        context.delete(mirror)
        entries.removeAll { $0.id == mirror.id }
        return date
    }
}
