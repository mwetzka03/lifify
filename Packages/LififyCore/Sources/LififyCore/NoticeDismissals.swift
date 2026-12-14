import Foundation

/// Home notices the person closed with their x. A notice is closed per occurrence: a one-time
/// notice by its own ID, a recurring one by its ID and day, so it is back the next day.
@MainActor
public enum NoticeDismissals {
    /// How long a closed occurrence is remembered; older ones can never show again anyway.
    static let keptDays = 60

    /// The key of a notice that returns each day, such as the morning check-off.
    public nonisolated static func dailyKey(_ id: String, on day: Date) -> String {
        "\(id)@\(day.dayKey)"
    }

    /// Whether the occurrence was closed.
    public static func isDismissed(_ key: String) -> Bool {
        LinkTable.map(.dismissedNotice)[key] != nil
    }

    /// Closes an occurrence and forgets those closed long ago.
    public static func dismiss(_ key: String, now: Date = AppClock.now) {
        LinkTable.set(.dismissedNotice, key: key, value: now.dayKey)
        prune(now: now)
    }

    /// Drops closed occurrences older than ``keptDays``.
    static func prune(now: Date) {
        guard let limit = Calendar.current.date(byAdding: .day, value: -keptDays, to: now)?.dayKey else { return }
        for (key, day) in LinkTable.map(.dismissedNotice) where day < limit {
            LinkTable.set(.dismissedNotice, key: key, value: nil)
        }
    }
}
