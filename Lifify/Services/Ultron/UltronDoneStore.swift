import Foundation
import LififyCore

/// The results of the entries Lifify took from Ultron: the last 50, and the ids already handled.
///
/// Both are device state and stay out of backups.
@MainActor
enum UltronDoneStore {
    static let resultsKey = "lifify.ultron.done"
    static let handledKey = "lifify.ultron.handled"
    /// How many results stay in the state file.
    static let keptResults = 50
    /// How many days a handled id is kept. An entry is refused after 30 days, so 60 is safe.
    static let handledDays = 60

    /// The last results, the newest last.
    static var results: [UltronDone] {
        guard let data = AppDefaults.store.data(forKey: resultsKey),
              let list = try? JSONDecoder().decode([UltronDone].self, from: data) else { return [] }
        return list
    }

    /// Adds a result and keeps the last 50.
    static func record(_ done: UltronDone) {
        let list = Array((results + [done]).suffix(keptResults))
        AppDefaults.store.set(try? JSONEncoder().encode(list), forKey: resultsKey)
    }

    /// The ids that were handled, with the day they were handled.
    private static var handled: [String: Date] {
        guard let data = AppDefaults.store.data(forKey: handledKey),
              let map = try? JSONDecoder().decode([String: Date].self, from: data) else { return [:] }
        return map
    }

    /// Whether an entry id was handled before.
    static func isHandled(_ id: String) -> Bool { handled[id] != nil }

    /// Remembers an id and forgets the ones older than 60 days.
    static func markHandled(_ id: String, now: Date = .now) {
        var map = handled
        map[id] = now
        let cutoff = now.addingTimeInterval(-Double(handledDays) * 86_400)
        map = map.filter { $0.value >= cutoff }
        AppDefaults.store.set(try? JSONEncoder().encode(map), forKey: handledKey)
    }
}
