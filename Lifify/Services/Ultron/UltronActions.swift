import Foundation
import LififyChallenges
import LififyCore
import LififyFinance
import SwiftData

/// Carries out one entry from Ultron on the database, through the same code the screens use.
///
/// A booking goes through `TransactionFormViewModel`, a check-off through `SiriActions`, and a new challenge through
/// `ChallengeFieldsWriter`. A refused entry changes nothing and returns its reason in `UltronRejection`.
@MainActor
struct UltronActions {
    let context: ModelContext
    let now: Date
    /// The areas that are switched on, and whether Ultron may enter at all.
    let enabled: Set<UltronAreaName>
    let allowsWriting: Bool
    let defaults: UserDefaults

    init(context: ModelContext, now: Date = .now, enabled: Set<UltronAreaName>, allowsWriting: Bool, defaults: UserDefaults = AppDefaults.store) {
        self.context = context
        self.now = now
        self.enabled = enabled
        self.allowsWriting = allowsWriting
        self.defaults = defaults
    }

    /// Carries out the entry and returns the sentence for the result.
    func apply(_ entry: UltronEntry) throws -> String {
        let fields = UltronFields(values: entry.data)
        switch entry.action {
        case "add_booking": try allow(.bookings); return try addBooking(fields)
        case "change_booking": try allow(.bookings); return try changeBooking(fields)
        case "delete_booking": try allow(.bookings); return try deleteBooking(fields)
        case "add_challenge": try allow(.challenges); return try addChallenge(fields)
        case "check_challenge": try allow(.challenges); return try checkChallenge(fields)
        case "add_shopping": try allow(.shopping); return try addShopping(fields)
        case "mark_shopping": try allow(.shopping); return try markShopping(fields)
        case "add_debt": try allow(.debts); return try addDebt(fields)
        case "settle_debt": try allow(.debts); return try settleDebt(fields)
        default: throw UltronRejection(message: Strings.General.ultronRefusedUnknownAction)
        }
    }

    private func allow(_ area: UltronAreaName) throws {
        guard allowsWriting, enabled.contains(area) else { throw UltronRejection(message: Strings.General.ultronRefusedNotAllowed) }
    }

    // MARK: - Lookups

    func all<T: PersistentModel>(_ type: T.Type) -> [T] { (try? context.fetch(FetchDescriptor<T>())) ?? [] }

    /// The names of people already in Lifify, so "Person 2" maps back and text is cleaned.
    var people: [String] { all(DebtEntry.self).map(\.contactName) + all(ExpenseGroupLine.self).map(\.name) }

    /// A sentence safe for Ultron: no names and no IBAN.
    func clean(_ text: String) -> String { UltronRedaction.clean(text, names: people, defaults: defaults) }

    private var builder: UltronStateBuilder {
        UltronStateBuilder(context: context, input: UltronBuildInput(enabled: [], allowsWriting: false, now: now, defaults: defaults))
    }

    /// The account the name stands for, as in the state file.
    func account(named name: String?) throws -> Account? {
        guard let name else { return nil }
        let names = builder.accountNames
        guard let id = names.first(where: { $0.value == name })?.key, let found = all(Account.self).first(where: { $0.id == id }) else {
            throw UltronRejection(message: Strings.General.ultronRefusedInvalid("account"))
        }
        return found
    }

    /// The account for a booking: the named one, the main account, or the first account that takes bookings.
    func bookingAccount(named name: String?) throws -> Account {
        if let named = try account(named: name) { return named }
        let usable = all(Account.self).filter { $0.kind != .portfolio && $0.kind != .savingsGroup }.sorted { $0.createdAt < $1.createdAt }
        guard let found = usable.first(where: \.isMain) ?? usable.first else {
            throw UltronRejection(message: Strings.General.ultronRefusedNoAccount)
        }
        return found
    }

    func budget(named name: String?) throws -> VariableBudget? {
        guard let name else { return nil }
        let names = builder.budgetNames
        guard let id = names.first(where: { $0.value == name })?.key, let found = all(VariableBudget.self).first(where: { $0.id == id }) else {
            throw UltronRejection(message: Strings.General.ultronRefusedInvalid("budget"))
        }
        return found
    }

    func notFound() -> UltronRejection { UltronRejection(message: Strings.General.ultronRefusedNotFound) }
    func failed() -> UltronRejection { UltronRejection(message: Strings.General.ultronRefusedFailed) }

    func save() throws {
        do { try context.save() } catch { throw failed() }
    }
}
