import Foundation
import LififyCore
import SwiftData

/// Cash rows of a statement: booked once, held back for review, or matched to an own transfer.
extension BankImportApplier {
    /// Books one cash row, or queues a question about it.
    ///
    /// - Parameters:
    ///   - row: The imported row.
    ///   - checking: The account being imported into.
    ///   - accounts: All accounts, used to recognize own transfers.
    ///   - entries: The ledger, updated with the result.
    ///   - known: The fingerprints already handled.
    ///   - review: Collects open questions.
    ///   - detectDuplicates: Whether known and similar rows are recognized.
    ///   - duplicates: The prepared decisions of the import, if any.
    ///   - context: The database context.
    /// - Returns: The new booking, or `nil` when the row was skipped or queued.
    public static func ingestCashRow(
        _ row: ImportedTransaction,
        checking: Account,
        accounts: [Account],
        entries: inout [LedgerEntry],
        known: inout Set<String>,
        review: inout ImportReview,
        detectDuplicates: Bool = true,
        duplicates: BankImportDuplicates.Plan? = nil,
        context: ModelContext
    ) -> LedgerEntry? {
        if known.contains(row.fingerprint) { return nil }
        if detectDuplicates, isAlreadyBooked(row, entries: entries) {
            known.insert(row.fingerprint)
            return nil
        }
        if let other = counterpartyAccount(for: row, checking: checking, accounts: accounts) {
            return ingestOwnTransfer(row, checking: checking, other: other, entries: &entries, known: &known, context: context)
        }
        // A booking from a notice is filled in, not booked twice; its assignments stay with its ID.
        if let notice = NoticeBookings.match(row, accountID: checking.id, in: entries) {
            NoticeBookings.fill(notice, with: row)
            known.insert(row.fingerprint)
            return nil
        }
        if detectDuplicates,
           holdsBack(row, accountID: checking.id, duplicates: duplicates, entries: entries, review: &review) {
            known.insert(row.fingerprint)
            return nil
        }
        let entry = ledgerEntry(for: row, checkingID: checking.id, portfolioID: nil)
        context.insert(entry)
        entries.append(entry)
        known.insert(row.fingerprint)
        return entry
    }

    /// Says whether the row is booked. A booking with the older fingerprint gets the current one.
    static func isAlreadyBooked(_ row: ImportedTransaction, entries: [LedgerEntry]) -> Bool {
        if entries.contains(where: { $0.importFingerprint == row.fingerprint }) { return true }
        guard let legacy = row.legacyFingerprint,
              let existing = entries.first(where: { $0.importFingerprint == legacy })
        else { return false }
        let purpose = BankImportService.purposeMark(notes: row.notes)
        guard purpose.isEmpty || existing.notes.contains(purpose) else { return false }
        existing.importFingerprint = row.fingerprint
        return true
    }

    /// Books a row between two own accounts once and removes its mirrored booking.
    static func ingestOwnTransfer(
        _ row: ImportedTransaction,
        checking: Account,
        other: Account,
        entries: inout [LedgerEntry],
        known: inout Set<String>,
        context: ModelContext
    ) -> LedgerEntry? {
        known.insert(row.fingerprint)
        let exists = transferExists(on: row.date, amount: row.amountCents, first: checking.id, second: other.id, entries: entries)
            || existingTransfer(on: row.date, amount: row.amountCents, first: checking.id, second: other.id, entries: entries, windowDays: 3) != nil
        guard !exists else { return nil }
        let entry = ledgerEntry(for: row, checkingID: checking.id, portfolioID: nil)
        context.insert(entry)
        entries.append(entry)
        bookTransfer(entry, row: row, checkingID: checking.id, otherID: other.id, entries: &entries)
        if let mirrorDate = removeMirror(of: row, on: other.id, checking: checking, entries: &entries, context: context, windowDays: 3),
           mirrorDate < entry.date {
            entry.date = mirrorDate
        }
        return entry
    }

    /// Says whether a row is skipped or waits for an answer instead of being booked.
    static func holdsBack(
        _ row: ImportedTransaction,
        accountID: UUID,
        duplicates: BankImportDuplicates.Plan?,
        entries: [LedgerEntry],
        review: inout ImportReview
    ) -> Bool {
        if let duplicates {
            if duplicates.shouldSkip(row.fingerprint) { return true }
            guard let choice = duplicates.reviewChoice(for: row.fingerprint) else { return false }
            review.similar.append(choice)
            return true
        }
        guard let existing = similarMatch(row: row, entries: entries, accountID: accountID) else { return false }
        let purpose = BankImportService.purposeMark(notes: row.notes)
        if !purpose.isEmpty, existing.notes.contains(purpose) {
            existing.importFingerprint = row.fingerprint
        } else {
            review.similar.append(similarChoice(row: row, existing: existing, accountID: accountID))
        }
        return true
    }

    /// Books the answers from the import review.
    ///
    /// - Parameters:
    ///   - review: The questions with their answers.
    ///   - context: The database context.
    /// - Throws: An error when the result cannot be saved.
    public static func commitReview(_ review: ImportReview, context: ModelContext) throws {
        var entries = try context.fetch(FetchDescriptor<LedgerEntry>())
        let accounts = try context.fetch(FetchDescriptor<Account>())
        for choice in review.similar where choice.include {
            let entry = LedgerEntry(
                date: choice.date,
                title: choice.title,
                notes: choice.notes,
                amountCents: choice.signedAmountCents,
                kind: choice.signedAmountCents < 0 ? .expense : .income,
                accountID: choice.accountID,
                importFingerprint: choice.fingerprint
            )
            context.insert(entry)
            entries.append(entry)
        }
        if let accountID = review.accountID,
           let cents = review.currentCents,
           let account = accounts.first(where: { $0.id == accountID }) {
            _ = ImportBalance.fitToCurrent(account: account, entries: &entries, currentCents: cents, context: context)
        }
        try context.save()
        relinkOwnAccounts(context: context)
        if let accountID = review.accountID, let cents = review.currentCents {
            BankImportCursor.mark(accountID, currentCents: cents)
        }
    }
}
