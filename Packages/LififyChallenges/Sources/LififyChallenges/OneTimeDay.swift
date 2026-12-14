import Foundation
import LififyCore
import SwiftData

/// The day of a one-time challenge. Without a chosen day it belongs to no day: it shows on the
/// challenge board but in no day agenda, until a day is set or an event on a day is linked.
@MainActor
public enum OneTimeDay {
    /// Marks that the repair below has run once.
    static let repairKey = "lifify.oneTimeDay.repaired"

    /// Before 0.7.0 the form had no day field for one-time challenges and stored the moment the
    /// form opened as their start, so every new one showed on the day it was made. This clears that
    /// stored moment once: a one-time challenge whose start lies within an hour of its creation and
    /// that has no event link loses its day. A day from an event or a reminder's due date stays.
    ///
    /// - Parameters:
    ///   - context: The database context.
    ///   - events: The stored calendar events, to keep the day of event-linked challenges.
    /// - Returns: The number of challenges that lost their day.
    @discardableResult
    public static func repairOnce(context: ModelContext, events: [ChallengeCalendarEvent]) -> Int {
        guard !AppDefaults.store.bool(forKey: repairKey) else { return 0 }
        AppDefaults.store.set(true, forKey: repairKey)
        let challenges = (try? context.fetch(FetchDescriptor<ChallengeItem>())) ?? []
        let cleared = challenges.filter { wasStampedOnCreation($0, events: events) }
        cleared.forEach { $0.startDate = nil }
        if !cleared.isEmpty { try? context.save() }
        return cleared.count
    }

    /// Whether a challenge's start is only the stamp of the moment it was made.
    static func wasStampedOnCreation(_ challenge: ChallengeItem, events: [ChallengeCalendarEvent]) -> Bool {
        guard challenge.recurrence == .none, challenge.category != .abstinence,
              let start = challenge.startDate,
              abs(start.timeIntervalSince(challenge.createdAt)) < 3_600
        else { return false }
        return ChallengeTimeStore.linkedEvents(for: challenge.id, in: events).isEmpty
    }
}
