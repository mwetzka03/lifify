import Foundation
import LififyCore

/// Short texts that say how a challenge repeats, such as "Weekly · Mon, Wed" or "Every 2 days".
@MainActor
public enum RecurrenceText {
    /// Describes the challenge's repetition, or `nil` for a one-time challenge.
    public static func describe(_ challenge: ChallengeItem) -> String? {
        let interval = max(ReminderLinkStore.metadata(for: challenge.externalIdentifier)?.interval ?? 1, 1)
        return describe(
            recurrence: challenge.recurrence,
            interval: interval,
            weekdays: challenge.weekdaySet,
            start: challenge.startDate
        )
    }

    /// Describes a repetition from its parts.
    ///
    /// - Parameters:
    ///   - recurrence: How often it repeats.
    ///   - interval: Every how many days, weeks, months, or years.
    ///   - weekdays: The weekdays of a weekly challenge, 1 = Sunday as in `Calendar`.
    ///   - start: The first day, which fixes the day of a monthly or yearly challenge.
    /// - Returns: The text, or `nil` when it happens once.
    public static func describe(recurrence: ChallengeRecurrence, interval: Int, weekdays: Set<Int>, start: Date?) -> String? {
        switch recurrence {
        case .none:
            return nil
        case .irregular:
            return recurrence.label
        case .daily:
            return interval > 1 ? L("Alle \(interval) Tage", "Every \(interval) days") : recurrence.label
        case .weekly:
            let head = interval > 1 ? L("Alle \(interval) Wochen", "Every \(interval) weeks") : recurrence.label
            let days = weekdayList(weekdays)
            return days.isEmpty ? head : "\(head) · \(days)"
        case .monthly:
            let head = interval > 1 ? L("Alle \(interval) Monate", "Every \(interval) months") : recurrence.label
            guard let start else { return head }
            return "\(head) · " + L("am \(Calendar.current.component(.day, from: start)).", "on day \(Calendar.current.component(.day, from: start))")
        case .yearly:
            let head = interval > 1 ? L("Alle \(interval) Jahre", "Every \(interval) years") : recurrence.label
            guard let start else { return head }
            let parts = Calendar.current.dateComponents([.day, .month], from: start)
            return "\(head) · " + String(format: "%02d.%02d.", parts.day ?? 1, parts.month ?? 1)
        }
    }

    /// The weekdays from Monday to Sunday, such as "Mo, Mi, Fr".
    public static func weekdayList(_ weekdays: Set<Int>) -> String {
        let order = [2, 3, 4, 5, 6, 7, 1]
        let german = [1: "So", 2: "Mo", 3: "Di", 4: "Mi", 5: "Do", 6: "Fr", 7: "Sa"]
        let english = [1: "Sun", 2: "Mon", 3: "Tue", 4: "Wed", 5: "Thu", 6: "Fri", 7: "Sat"]
        return order.filter(weekdays.contains).map { L(german[$0] ?? "", english[$0] ?? "") }.joined(separator: ", ")
    }

    /// Splits a day's challenges into the ordinary ones and the daily quests, which repeat every day.
    public static func splitDailyQuests(_ challenges: [ChallengeItem]) -> (others: [ChallengeItem], daily: [ChallengeItem]) {
        (challenges.filter { $0.recurrence != .daily }, challenges.filter { $0.recurrence == .daily })
    }
}
