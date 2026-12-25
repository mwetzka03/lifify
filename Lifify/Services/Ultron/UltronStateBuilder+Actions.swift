import Foundation
import LififyCore
import LififyChallenges
import SwiftData

/// What Ultron may do, written into the state. Only what is allowed and possible right now.
extension UltronStateBuilder {
    /// The actions of the areas that are switched on. A booking needs at least one account.
    func actions() -> [String: UltronAction] {
        var result: [String: UltronAction] = [:]
        if input.enabled.contains(.bookings), !accounts.isEmpty {
            result["add_booking"] = addBookingAction()
            result["change_booking"] = changeBookingAction()
            result["delete_booking"] = UltronAction(about: Strings.General.ultronActionDeleteBooking, fields: ["id": idField()])
        }
        if input.enabled.contains(.challenges) {
            result["add_challenge"] = addChallengeAction()
            result["check_challenge"] = UltronAction(about: Strings.General.ultronActionCheckChallenge, fields: ["id": idField()])
        }
        if input.enabled.contains(.shopping) {
            result["add_shopping"] = addShoppingAction()
            result["mark_shopping"] = UltronAction(about: Strings.General.ultronActionMarkShopping, fields: [
                "id": idField(),
                "bought": UltronField(type: "bool", label: Strings.General.ultronLabelBought, required: true)
            ])
        }
        if input.enabled.contains(.debts) {
            result["add_debt"] = addDebtAction()
            result["settle_debt"] = UltronAction(about: Strings.General.ultronActionSettleDebt, fields: [
                "id": idField(),
                "settled": UltronField(type: "bool", label: Strings.General.ultronLabelSettled, required: true)
            ])
        }
        return result
    }

    /// The id of an existing record.
    private func idField() -> UltronField {
        UltronField(type: "text", label: Strings.General.ultronLabelId, required: true)
    }

    private func accountChoices() -> [String] { accounts.sorted { $0.createdAt < $1.createdAt }.compactMap { accountNames[$0.id] } }

    private func addBookingAction() -> UltronAction {
        UltronAction(about: Strings.General.ultronActionAddBooking, fields: [
            "kind": UltronField(type: "choice", label: Strings.General.ultronLabelKind, required: true, choices: ["expense", "income", "transfer"]),
            "title": UltronField(type: "text", label: Strings.General.ultronLabelTitle, required: true),
            "amount": UltronField(type: "number", label: Strings.General.ultronLabelAmount, about: Strings.General.ultronAboutPositive, required: true),
            "date": UltronField(type: "date", label: Strings.General.ultronLabelDate, about: Strings.General.ultronAboutDefaultToday),
            "account": UltronField(type: "choice", label: Strings.General.ultronLabelAccount, about: Strings.General.ultronAboutDefaultMainAccount, choices: accountChoices(), names: true),
            "to_account": UltronField(type: "choice", label: Strings.General.ultronLabelToAccount, about: Strings.General.ultronAboutOnlyTransfer, choices: accountChoices(), names: true),
            "budget": UltronField(type: "choice", label: Strings.General.ultronLabelBudget, about: Strings.General.ultronAboutOnlyExpense, choices: budgets.compactMap { budgetNames[$0.id] })
        ])
    }

    private func changeBookingAction() -> UltronAction {
        UltronAction(about: Strings.General.ultronActionChangeBooking, fields: [
            "id": idField(),
            "title": UltronField(type: "text", label: Strings.General.ultronLabelTitle),
            "amount": UltronField(type: "number", label: Strings.General.ultronLabelAmount, about: Strings.General.ultronAboutPositive),
            "date": UltronField(type: "date", label: Strings.General.ultronLabelDate),
            "account": UltronField(type: "choice", label: Strings.General.ultronLabelAccount, choices: accountChoices(), names: true),
            "budget": UltronField(type: "choice", label: Strings.General.ultronLabelBudget, about: Strings.General.ultronAboutOnlyExpense, choices: budgets.compactMap { budgetNames[$0.id] })
        ])
    }

    private func addChallengeAction() -> UltronAction {
        let categories = [ChallengeCategory.health, .habit, .sport, .todo, .other].map(\.rawValue)
        let recurrences = [ChallengeRecurrence.none, .daily, .weekly, .monthly, .yearly].map(\.rawValue)
        return UltronAction(about: Strings.General.ultronActionAddChallenge, fields: [
            "title": UltronField(type: "text", label: Strings.General.ultronLabelTitle, required: true),
            "category": UltronField(type: "choice", label: Strings.General.ultronLabelCategory, choices: categories),
            "recurrence": UltronField(type: "choice", label: Strings.General.ultronLabelRecurrence, choices: recurrences),
            "date": UltronField(type: "date", label: Strings.General.ultronLabelDate),
            "weekdays": UltronField(type: "text", label: Strings.General.ultronLabelWeekdays, about: Strings.General.ultronAboutWeekdayNumbers),
            "coins": UltronField(type: "number", label: Strings.General.ultronLabelCoins)
        ])
    }

    private func addShoppingAction() -> UltronAction {
        UltronAction(about: Strings.General.ultronActionAddShopping, fields: [
            "title": UltronField(type: "text", label: Strings.General.ultronLabelTitle, required: true),
            "price": UltronField(type: "number", label: Strings.General.ultronLabelPrice),
            "date": UltronField(type: "date", label: Strings.General.ultronLabelDate),
            "group": UltronField(type: "text", label: Strings.General.ultronLabelGroup)
        ])
    }

    private func addDebtAction() -> UltronAction {
        UltronAction(about: Strings.General.ultronActionAddDebt, fields: [
            "person": UltronField(type: "text", label: Strings.General.ultronLabelPerson, about: Strings.General.ultronAboutPersonName, required: true),
            "title": UltronField(type: "text", label: Strings.General.ultronLabelTitle, required: true),
            "amount": UltronField(type: "number", label: Strings.General.ultronLabelAmount, about: Strings.General.ultronAboutPositive, required: true),
            "direction": UltronField(type: "choice", label: Strings.General.ultronLabelDirection, about: Strings.General.ultronAboutOwedToMe, required: true, choices: ["owed_to_me", "i_owe"]),
            "date": UltronField(type: "date", label: Strings.General.ultronLabelDate, about: Strings.General.ultronAboutDefaultToday)
        ])
    }
}
