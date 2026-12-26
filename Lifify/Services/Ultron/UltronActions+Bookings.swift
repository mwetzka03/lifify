import Foundation
import LififyCore
import LififyFinance
import SwiftData

/// The three booking actions. They fill the booking form's view model and let it save, so the rules are the same.
extension UltronActions {
    private func save(_ model: TransactionFormViewModel) throws {
        let saved = model.save(
            context: context,
            pools: all(BudgetPool.self),
            allSplits: all(TransactionSplit.self),
            accounts: all(Account.self),
            entries: all(LedgerEntry.self)
        )
        guard saved else {
            throw UltronRejection(message: Strings.General.ultronRefusedBooking(clean(model.errorMessage ?? Strings.General.ultronRefusedFailed)))
        }
    }

    func addBooking(_ fields: UltronFields) throws -> UltronOutcome {
        let category: BookingCategory
        switch try fields.requiredText("kind") {
        case "expense": category = .expense
        case "income": category = .income
        case "transfer": category = .transfer
        default: throw UltronRejection(message: Strings.General.ultronRefusedInvalid("kind"))
        }
        let title = try fields.requiredText("title")
        let cents = try fields.requiredCents("amount")
        let model = TransactionFormViewModel(entry: nil, splits: [], lockedCategory: category)
        model.title = title
        model.date = try fields.day("date") ?? now
        model.amountText = Money.inputText(cents: cents)
        let own = try bookingAccount(named: try fields.text("account"))
        if category == .transfer {
            guard let target = try account(named: try fields.text("to_account")) else {
                throw UltronRejection(message: Strings.General.ultronRefusedMissing("to_account"))
            }
            model.fromAccountID = own.id
            model.toAccountID = target.id
        } else {
            model.accountID = own.id
        }
        if category == .expense, let budget = try budget(named: try fields.text("budget")) {
            model.variableSplits = [SplitDraft(targetID: budget.id, amountText: model.amountText)]
        }
        try save(model)
        return UltronOutcome(
            Strings.General.ultronDoneBookingAdded(clean(title), Money.string(cents: cents)),
            locked: Strings.General.ultronDoneBookingAdded(clean(title), UltronNotice.hiddenAmount),
            undo: .deleteBooking(model.id)
        )
    }

    func changeBooking(_ fields: UltronFields) throws -> UltronOutcome {
        let entry = try bookingEntry(fields)
        let model = TransactionFormViewModel(entry: entry, splits: all(TransactionSplit.self))
        model.refineIfNeeded(accounts: all(Account.self))
        var changed = false
        if let title = try fields.text("title") { model.title = title; changed = true }
        if let cents = try fields.cents("amount") { model.amountText = Money.inputText(cents: cents); changed = true }
        if let day = try fields.day("date") { model.date = day; changed = true }
        if let name = try fields.text("account") {
            guard !model.category.usesTwoAccounts, let account = try account(named: name) else {
                throw UltronRejection(message: Strings.General.ultronRefusedInvalid("account"))
            }
            model.accountID = account.id
            changed = true
        }
        if let name = try fields.text("budget") {
            guard model.category == .expense, let budget = try budget(named: name) else {
                throw UltronRejection(message: Strings.General.ultronRefusedInvalid("budget"))
            }
            model.variableSplits = [SplitDraft(targetID: budget.id, amountText: model.amountText)]
            changed = true
        }
        guard changed else { throw UltronRejection(message: Strings.General.ultronRefusedMissing("title")) }
        try save(model)
        return UltronOutcome(Strings.General.ultronDoneBookingChanged(clean(model.title)))
    }

    func deleteBooking(_ fields: UltronFields) throws -> UltronOutcome {
        let entry = try bookingEntry(fields)
        let title = entry.title
        BookingList.delete(entry, splits: all(TransactionSplit.self), context: context)
        return UltronOutcome(Strings.General.ultronDoneBookingDeleted(clean(title)))
    }

    /// The booking behind an id. Generated bookings (portfolio, interest, corrections) are left alone.
    private func bookingEntry(_ fields: UltronFields) throws -> LedgerEntry {
        let id = try fields.id()
        guard let entry = all(LedgerEntry.self).first(where: { $0.id == id }) else { throw notFound() }
        let category = BookingClassification.category(of: entry, accounts: all(Account.self), viewedAccountID: nil)
        guard category.allowsManualEntry else { throw UltronRejection(message: Strings.General.ultronRefusedInvalid("id")) }
        return entry
    }
}
