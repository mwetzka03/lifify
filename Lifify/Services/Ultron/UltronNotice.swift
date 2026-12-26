import Foundation
import LififyCore
import LififyFinance
import SwiftData

/// How a new record from Ultron is taken back.
enum UltronUndo: Codable, Equatable {
    case deleteBooking(UUID)
    case deleteChallenge(UUID)
    case deleteShopping(UUID)
    case deleteDebt(UUID)
}

/// One thing Ultron entered, shown once as "Von Ultron eingetragen" until the person closes it.
struct UltronNotice: Codable, Equatable, Identifiable {
    /// The id of the entry.
    let id: String
    let message: String
    /// The sentence without amounts, shown while the finance area is locked. Nil when the sentence has none.
    let lockedMessage: String?
    /// Only new records can be taken back.
    let undo: UltronUndo?
    let created: Date

    /// What stands in place of an amount while the finance area is locked.
    static let hiddenAmount = "•••"

    /// The sentence to show: without amounts while the finance area is locked.
    func text(locked: Bool) -> String {
        locked ? (lockedMessage ?? message) : message
    }
}

/// The notices that are still open. Device state, outside backups.
@MainActor
enum UltronNoticeStore {
    static let key = "lifify.ultron.notices"
    /// How many notices are kept at most.
    static let limit = 20

    /// The open notices, the oldest first.
    static var pending: [UltronNotice] {
        guard let data = AppDefaults.store.data(forKey: key),
              let list = try? JSONDecoder().decode([UltronNotice].self, from: data) else { return [] }
        return list
    }

    /// The title above the notices.
    static var title: String { Strings.General.ultronNoticeTitle }

    static func add(_ notice: UltronNotice) {
        store(Array((pending + [notice]).suffix(limit)))
    }

    /// Closes a notice without taking anything back.
    static func dismiss(_ id: String) {
        store(pending.filter { $0.id != id })
    }

    /// Closes all notices.
    static func dismissAll() { store([]) }

    /// Takes a new record back. The notice closes either way.
    ///
    /// - Returns: Whether something was deleted; false when the notice has no undo or the record is gone.
    @discardableResult
    static func undo(_ id: String, context: ModelContext) -> Bool {
        guard let notice = pending.first(where: { $0.id == id }) else { return false }
        dismiss(id)
        guard let undo = notice.undo else { return false }
        switch undo {
        case .deleteBooking(let entryID):
            let entries = (try? context.fetch(FetchDescriptor<LedgerEntry>())) ?? []
            guard let entry = entries.first(where: { $0.id == entryID }) else { return false }
            BookingList.delete(entry, splits: (try? context.fetch(FetchDescriptor<TransactionSplit>())) ?? [], context: context)
        case .deleteChallenge(let challengeID):
            let items = (try? context.fetch(FetchDescriptor<ChallengeItem>())) ?? []
            guard let item = items.first(where: { $0.id == challengeID }) else { return false }
            ChallengeDeletion.delete(item, context: context)
        case .deleteShopping(let itemID):
            let items = (try? context.fetch(FetchDescriptor<ShoppingItem>())) ?? []
            guard let item = items.first(where: { $0.id == itemID }) else { return false }
            context.delete(item)
            try? context.save()
        case .deleteDebt(let debtID):
            let debts = (try? context.fetch(FetchDescriptor<DebtEntry>())) ?? []
            guard let debt = debts.first(where: { $0.id == debtID }) else { return false }
            context.delete(debt)
            try? context.save()
        }
        return true
    }

    private static func store(_ list: [UltronNotice]) {
        AppDefaults.store.set(try? JSONEncoder().encode(list), forKey: key)
    }
}
