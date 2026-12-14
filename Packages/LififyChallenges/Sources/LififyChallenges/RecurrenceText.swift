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
            return interval > 1 ? Strings.Challenges.everyDays(interval) : recurrence.label
        case .weekly:
            let head = interval > 1 ? Strings.Challenges.everyWeeks(interval) : recurrence.label
            let days = weekdayList(weekdays)
            return days.isEmpty ? head : "\(head) · \(days)"
        case .monthly:
            let head = interval > 1 ? Strings.Challenges.everyMonths(interval) : recurrence.label
            guard let start else { return head }
            return "\(head) · " + Strings.Challenges.onDay(Calendar.current.component(.day, from: start))
        case .yearly:
            let head = interval > 1 ? Strings.Challenges.everyYears(interval) : recurrence.label
            guard let start else { return head }
            let parts = Calendar.current.dateComponents([.day, .month], from: start)
            return "\(head) · " + String(format: "%02d.%02d.", parts.day ?? 1, parts.month ?? 1)
        }
    }

    /// The weekdays from Monday to Sunday, such as "Mo, Mi, Fr".
    public static func weekdayList(_ weekdays: Set<Int>) -> String {
        let order = [2, 3, 4, 5, 6, 7, 1]
        // The short names are in General.strings as "weekday.short.<1–7>", Sunday being 1.
        return order.filter(weekdays.contains).map { Localizer.text("General", "weekday.short.\($0)") }.joined(separator: ", ")
    }

    /// Splits a day's challenges into the ordinary ones and those that repeat every day.
    public static func splitDailyQuests(_ challenges: [ChallengeItem]) -> (others: [ChallengeItem], daily: [ChallengeItem]) {
        (challenges.filter { $0.recurrence != .daily }, challenges.filter { $0.recurrence == .daily })
    }
}
