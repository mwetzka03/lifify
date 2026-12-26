import Foundation
import LififyChallenges
import LififyCore
import LififyFinance
import SwiftData

/// The shopping list and debt actions.
extension UltronActions {
    func addShopping(_ fields: UltronFields) throws -> UltronOutcome {
        let title = try fields.requiredText("title")
        let item = ShoppingItem(
            name: title,
            amountCents: try fields.cents("price", allowZero: true) ?? 0,
            plannedDate: try fields.day("date"),
            groupName: try fields.text("group") ?? ""
        )
        context.insert(item)
        try save()
        return UltronOutcome(Strings.General.ultronDoneShoppingAdded(clean(title)), undo: .deleteShopping(item.id))
    }

    func markShopping(_ fields: UltronFields) throws -> UltronOutcome {
        let id = try fields.id()
        let bought = try fields.bool("bought")
        guard let item = all(ShoppingItem.self).first(where: { $0.id == id }) else { throw notFound() }
        if !bought, !FinanceService.shoppingBookings(for: item.id, entries: all(LedgerEntry.self)).isEmpty {
            throw UltronRejection(message: Strings.General.ultronRefusedInvalid("bought"))
        }
        item.isPurchased = bought
        try save()
        return UltronOutcome(bought ? Strings.General.ultronDoneShoppingMarked(clean(item.name)) : Strings.General.ultronDoneShoppingUnmarked(clean(item.name)))
    }

    func addDebt(_ fields: UltronFields) throws -> UltronOutcome {
        let person = UltronPeople.realName(for: try fields.requiredText("person"), names: people, defaults: defaults)
        let title = try fields.requiredText("title")
        let cents = try fields.requiredCents("amount")
        let direction: DebtDirection
        switch try fields.requiredText("direction") {
        case "owed_to_me": direction = .owedToMe
        case "i_owe": direction = .iOwe
        default: throw UltronRejection(message: Strings.General.ultronRefusedInvalid("direction"))
        }
        let debt = DebtEntry(contactName: person, title: title, amountCents: cents, direction: direction, date: try fields.day("date") ?? now)
        context.insert(debt)
        try save()
        return UltronOutcome(
            Strings.General.ultronDoneDebtAdded(clean(title), Money.string(cents: cents)),
            locked: Strings.General.ultronDoneDebtAdded(clean(title), UltronNotice.hiddenAmount),
            undo: .deleteDebt(debt.id)
        )
    }

    func settleDebt(_ fields: UltronFields) throws -> UltronOutcome {
        let id = try fields.id()
        let settled = try fields.bool("settled")
        guard let debt = all(DebtEntry.self).first(where: { $0.id == id }) else { throw notFound() }
        debt.isSettled = settled
        try save()
        return UltronOutcome(settled ? Strings.General.ultronDoneDebtSettled(clean(debt.title)) : Strings.General.ultronDoneDebtReopened(clean(debt.title)))
    }
}
