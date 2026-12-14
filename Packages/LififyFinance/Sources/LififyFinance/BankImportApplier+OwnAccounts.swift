import Foundation
import LififyCore
import SwiftData

/// Links bookings between own accounts after an import, by IBAN, by name, and by a similar booking.
extension BankImportApplier {
    /// Own-account transfers can land a banking day or two later than they left.
    public static let ownAccountWindowDays = 3

    /// A booking between two of your own accounts is a transfer. Combined it is neutral.
    /// On the sending account it leaves, and on the receiving account it arrives.
    /// Two cash bookings on the same day with the same amount both stay.
    public static func relinkOwnAccounts(context: ModelContext) {
        guard var entries = try? context.fetch(FetchDescriptor<LedgerEntry>()) else { return }
        let accounts = (try? context.fetch(FetchDescriptor<Account>())) ?? []
        rememberTradeRepublicIBAN(entries: entries, accounts: accounts)
        let checking = accounts.filter { $0.kind != .portfolio && $0.kind != .savingsGroup }
        var changed = linkByIBAN(accounts: accounts, checking: checking, entries: &entries, context: context)
        if collapseTransferMirrors(entries: &entries, checkingIDs: Set(checking.map(\.id)), context: context) {
            changed = true
        }
        if mergeNamedTradeRepublicMoves(entries: &entries, accounts: checking, context: context) {
            changed = true
        }
        guard changed else { return }
        try? context.save()
    }

    /// Turns bookings whose counterparty IBAN is an own account into transfers.
    ///
    /// - Returns: `true` when a booking changed.
    static func linkByIBAN(
        accounts: [Account],
        checking: [Account],
        entries: inout [LedgerEntry],
        context: ModelContext
    ) -> Bool {
        let withIBAN = checking.filter { !normalizedIBAN($0.iban).isEmpty }
        guard withIBAN.count > 1 else { return false }
        var changed = false
        for entry in entries where entry.kind == .income || entry.kind == .expense {
            guard let accountID = entry.accountID else { continue }
            let parsed = BankImportService.ibans(from: entry.notes, amountCents: entry.amountCents)
            let counterparty = normalizedIBAN(entry.amountCents >= 0 ? parsed.sender : parsed.recipient)
            guard !counterparty.isEmpty,
                  let other = withIBAN.first(where: { $0.id != accountID && normalizedIBAN($0.iban) == counterparty })
            else { continue }
            linkEntry(entry, accountID: accountID, other: other, counterparty: counterparty, accounts: accounts, entries: &entries, context: context)
            changed = true
        }
        return changed
    }

    /// Merges a booking into its existing transfer, or turns it into one.
    static func linkEntry(
        _ entry: LedgerEntry,
        accountID: UUID,
        other: Account,
        counterparty: String,
        accounts: [Account],
        entries: inout [LedgerEntry],
        context: ModelContext
    ) {
        if let existing = existingTransfer(
            on: entry.date, amount: entry.amountCents, first: accountID, second: other.id,
            entries: entries, windowDays: ownAccountWindowDays
        ) {
            if entry.date < existing.date { existing.date = entry.date }
            context.delete(entry)
            entries.removeAll { $0.id == entry.id }
            return
        }
        let row = transferRow(for: entry, date: entry.date, counterparty: counterparty)
        bookTransfer(entry, row: row, checkingID: accountID, otherID: other.id, entries: &entries)
        if let source = accounts.first(where: { $0.id == accountID }),
           let mirrorDate = removeMirror(of: row, on: other.id, checking: source, entries: &entries, context: context, windowDays: 3),
           mirrorDate < entry.date {
            entry.date = mirrorDate
        }
    }

    /// An income or expense that already has a matching own-account transfer is the same payment twice.
    static func collapseTransferMirrors(
        entries: inout [LedgerEntry],
        checkingIDs: Set<UUID>,
        context: ModelContext
    ) -> Bool {
        var changed = false
        for entry in entries where entry.kind == .income || entry.kind == .expense {
            guard let accountID = entry.accountID, checkingIDs.contains(accountID) else { continue }
            let matches = entries.filter { transfer in
                guard transfer.kind == .transfer, abs(transfer.amountCents) == abs(entry.amountCents) else {
                    return false
                }
                guard withinDays(transfer.date, of: entry.date, days: ownAccountWindowDays) else { return false }
                let ends = Set([transfer.fromAccountID, transfer.toAccountID].compactMap { $0 })
                return ends.contains(accountID) && ends.contains(where: { checkingIDs.contains($0) && $0 != accountID })
            }
            guard !matches.isEmpty else { continue }
            let earliest = ([entry.date] + matches.map(\.date)).min() ?? entry.date
            for transfer in matches where transfer.date > earliest {
                transfer.date = earliest
            }
            context.delete(entry)
            entries.removeAll { $0.id == entry.id }
            changed = true
        }
        return changed
    }

    /// A payment that names Trade Republic on one account and lands as cash on Trade Republic is one transfer.
    static func mergeNamedTradeRepublicMoves(
        entries: inout [LedgerEntry],
        accounts: [Account],
        context: ModelContext
    ) -> Bool {
        guard let tradeRepublic = accounts.first(where: {
            $0.kind == .checking && $0.name.caseInsensitiveCompare("Trade Republic") == .orderedSame
        }) else { return false }
        var changed = false
        for entry in entries where entry.kind == .income || entry.kind == .expense {
            guard let accountID = entry.accountID, accountID != tradeRepublic.id, mentionsTradeRepublic(entry) else { continue }
            mergeNamedMove(entry, accountID: accountID, tradeRepublic: tradeRepublic, entries: &entries, context: context)
            changed = true
        }
        return changed
    }

    /// Replaces a payment and its cash arrival on Trade Republic with one transfer.
    static func mergeNamedMove(
        _ entry: LedgerEntry,
        accountID: UUID,
        tradeRepublic: Account,
        entries: inout [LedgerEntry],
        context: ModelContext
    ) {
        let matches = entries.filter { other in
            other.id != entry.id
                && other.accountID == tradeRepublic.id
                && (other.kind == .income || other.kind == .expense)
                && abs(other.amountCents) == abs(entry.amountCents)
                && withinDays(other.date, of: entry.date, days: ownAccountWindowDays)
        }
        let existing = existingTransfer(
            on: entry.date, amount: entry.amountCents, first: accountID, second: tradeRepublic.id,
            entries: entries, windowDays: ownAccountWindowDays
        )
        if let existing {
            existing.date = ([entry.date, existing.date] + matches.map(\.date)).min() ?? entry.date
            context.delete(entry)
            entries.removeAll { $0.id == entry.id }
        } else {
            let earliest = ([entry.date] + matches.map(\.date)).min() ?? entry.date
            let row = transferRow(for: entry, date: earliest, counterparty: "")
            bookTransfer(entry, row: row, checkingID: accountID, otherID: tradeRepublic.id, entries: &entries)
            entry.date = earliest
        }
        for match in matches {
            context.delete(match)
            entries.removeAll { $0.id == match.id }
        }
    }

    /// The import row a booking stands for when it becomes a transfer; an empty counterparty
    /// leaves the sender and recipient IBANs empty.
    static func transferRow(for entry: LedgerEntry, date: Date, counterparty: String) -> ImportedTransaction {
        let inbound = entry.amountCents >= 0
        return ImportedTransaction(
            date: date,
            title: entry.title,
            notes: entry.notes,
            amountCents: entry.amountCents,
            iban: counterparty,
            senderIBAN: inbound ? counterparty : "",
            recipientIBAN: inbound ? "" : counterparty,
            fingerprint: entry.importFingerprint ?? entry.id.uuidString
        )
    }

    /// Says whether a booking mentions Trade Republic.
    static func mentionsTradeRepublic(_ entry: LedgerEntry) -> Bool {
        "\(entry.title)\n\(entry.notes)"
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
            .contains("trade republic")
    }

    /// A booking that names Trade Republic and already shows the other account's IBAN
    /// fills the empty Trade Republic IBAN, so the payment can become a transfer.
    static func rememberTradeRepublicIBAN(entries: [LedgerEntry], accounts: [Account]) {
        guard let tradeRepublic = accounts.first(where: {
            $0.kind == .checking
                && $0.name.caseInsensitiveCompare("Trade Republic") == .orderedSame
                && normalizedIBAN($0.iban).isEmpty
        }) else { return }
        let owned = Set(accounts.compactMap { account -> String? in
            let value = normalizedIBAN(account.iban)
            return value.isEmpty ? nil : value
        })
        for entry in entries {
            let text = "\(entry.title)\n\(entry.notes)"
                .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
            guard text.contains("trade republic") else { continue }
            let parsed = BankImportService.ibans(from: entry.notes, amountCents: entry.amountCents)
            let sender = normalizedIBAN(parsed.sender)
            let recipient = normalizedIBAN(parsed.recipient)
            guard !sender.isEmpty, !recipient.isEmpty, sender != recipient else { continue }
            let candidate: String
            if owned.contains(sender), !owned.contains(recipient) {
                candidate = recipient
            } else if owned.contains(recipient), !owned.contains(sender) {
                candidate = sender
            } else {
                continue
            }
            tradeRepublic.iban = candidate
            return
        }
    }

    /// Builds a question about a similar booking.
    static func similarChoice(
        row: ImportedTransaction,
        existing: LedgerEntry,
        accountID: UUID
    ) -> ImportSimilarChoice {
        ImportSimilarChoice(
            id: UUID(),
            fingerprint: row.fingerprint,
            date: row.date,
            title: row.title,
            notes: row.notes,
            signedAmountCents: row.amountCents,
            accountID: accountID,
            existingTitle: existing.title,
            existingDate: existing.date,
            existingAmountCents: existing.amountCents
        )
    }

    /// Finds a booking similar to the row.
    static func similarMatch(
        row: ImportedTransaction,
        entries: [LedgerEntry],
        accountID: UUID
    ) -> LedgerEntry? {
        let amount = abs(row.amountCents)
        let rowPurpose = BankImportService.purposeMark(notes: row.notes)
        return entries.first { entry in
            guard entry.kind != .adjustment else { return false }
            guard entry.accountID == accountID else { return false }
            guard abs(entry.amountCents) == amount else { return false }
            guard withinDays(entry.date, of: row.date, days: 3) else { return false }
            guard payeesMatch(row.title, entry.title) else { return false }
            if !rowPurpose.isEmpty, !entry.notes.contains(rowPurpose) { return false }
            return true
        }
    }

    /// The shop or payee, without the place that Sparkasse appends after a slash.
    static func payeesMatch(_ lhs: String, _ rhs: String) -> Bool {
        let left = payeeKey(lhs)
        let right = payeeKey(rhs)
        guard left.count >= 4, right.count >= 4 else { return false }
        if left == right { return true }
        let shorter = left.count <= right.count ? left : right
        let longer = left.count <= right.count ? right : left
        return shorter.count >= 8 && longer.hasPrefix(shorter)
    }

    /// Reduces a title to its main payee.
    static func payeeKey(_ title: String) -> String {
        let head = title.split(whereSeparator: { $0 == "/" || $0 == "|" }).first.map(String.init) ?? title
        let folded = head.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
        return String(folded.filter { $0.isLetter || $0.isNumber })
    }

    /// Finds an existing transfer on that day.
    static func existingTransfer(
        on date: Date,
        amount: Int,
        first: UUID,
        second: UUID,
        entries: [LedgerEntry],
        windowDays: Int
    ) -> LedgerEntry? {
        let absAmount = abs(amount)
        return entries.first { entry in
            guard entry.kind == .transfer, abs(entry.amountCents) == absAmount else { return false }
            guard withinDays(entry.date, of: date, days: windowDays) else { return false }
            let ends = Set([entry.fromAccountID, entry.toAccountID].compactMap { $0 })
            return ends == [first, second]
        }
    }

    /// Says whether two dates lie within a number of days.
    static func withinDays(_ date: Date, of other: Date, days: Int) -> Bool {
        let calendar = Calendar.current
        let delta = abs(calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: date),
            to: calendar.startOfDay(for: other)
        ).day ?? 0)
        return delta <= days
    }

    /// Says whether the row and booking share an IBAN.
    static func sharesIBAN(_ row: ImportedTransaction, entry: LedgerEntry) -> Bool {
        let candidates = [row.senderIBAN, row.recipientIBAN, row.iban]
            .map(normalizedIBAN)
            .filter { !$0.isEmpty }
        guard !candidates.isEmpty else { return false }
        let parsed = BankImportService.ibans(from: entry.notes, amountCents: entry.amountCents)
        let known = [parsed.sender, parsed.recipient].map(normalizedIBAN).filter { !$0.isEmpty }
        if candidates.contains(where: known.contains) { return true }
        let haystack = normalizedIBAN(entry.notes + " " + entry.title)
        return candidates.contains { haystack.contains($0) }
    }
}
