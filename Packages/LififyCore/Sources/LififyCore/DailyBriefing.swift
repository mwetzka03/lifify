import Foundation

/// One entry of the morning briefing.
public struct DailyBriefingLine: Equatable {
    public var title: String
    public var detail: String

    public init(title: String, detail: String) {
        self.title = title
        self.detail = detail
    }
}

/// The text of the daily push. It only formats values it is given.
public enum DailyBriefing {
    /// Builds the briefing text from the day's items.
    ///
    /// - Parameters:
    ///   - events: Today's events.
    ///   - challenges: Today's open challenges.
    ///   - rewards: Rewards to mention.
    ///   - expenses: Today's expected expenses.
    /// - Returns: The notification text.
    public static func text(
        events: [DailyBriefingLine],
        challenges: [DailyBriefingLine],
        rewards: [DailyBriefingLine],
        expenses: [DailyBriefingLine]
    ) -> String {
        var lines: [String] = []
        if !events.isEmpty {
            lines.append(labeled(Strings.General.events, events))
        }
        if !challenges.isEmpty {
            lines.append(labeled(Strings.General.challenges, challenges))
        }
        if !rewards.isEmpty {
            lines.append(labeled(Strings.General.rewards, rewards))
        }
        if !expenses.isEmpty {
            lines.append(labeled(Strings.General.expenses, expenses))
        }
        if lines.isEmpty {
            return Strings.General.nothingIsScheduledToday
        }
        let joined = lines.joined(separator: "\n")
        if joined.count <= 500 { return joined }
        return String(joined.prefix(497)) + "…"
    }

    /// A bonus reached before real time, or one nobody queued, should notify now.
    public static func shouldDeliverBonusNow(due: Date, realNow: Date, alreadyQueued: Bool) -> Bool {
        if due > realNow { return true }
        return !alreadyQueued
    }

    /// Formats one titled block with at most four lines.
    private static func labeled(_ title: String, _ lines: [DailyBriefingLine]) -> String {
        let body = lines.prefix(4).map { line in
            line.detail.isEmpty ? line.title : "\(line.title) \(line.detail)"
        }.joined(separator: ", ")
        return "\(title): \(body)"
    }
}

/// A time of day for the briefing.
public struct BriefingClock: Equatable {
    public var hour: Int
    public var minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = hour
        self.minute = minute
    }
}

/// Monday through Sunday, each with its own clock. A missing day uses the fallback.
public enum BriefingSchedule {
    public static let weekdays = [2, 3, 4, 5, 6, 7, 1]

    /// Returns the weekday's time, or the general one.
    public static func clock(weekday: Int, overrides: [Int: BriefingClock], fallback: BriefingClock) -> BriefingClock {
        let clock = overrides[weekday] ?? fallback
        return BriefingClock(
            hour: min(max(clock.hour, 0), 23),
            minute: min(max(clock.minute, 0), 59)
        )
    }

    /// The full name of a weekday, where 1 is Sunday.
    public static func weekdayLabel(_ weekday: Int) -> String {
        switch weekday {
        case 2: Strings.General.monday
        case 3: Strings.General.tuesday
        case 4: Strings.General.wednesday
        case 5: Strings.General.thursday
        case 6: Strings.General.friday
        case 7: Strings.General.saturday
        case 1: Strings.General.sunday
        default: ""
        }
    }
}

/// The stored time and switch of one weekday.
public struct StoredBriefingDay: Equatable {
    public var hour: Int
    public var minute: Int
    public var enabled: Bool

    public init(hour: Int, minute: Int, enabled: Bool) {
        self.hour = hour
        self.minute = minute
        self.enabled = enabled
    }
}

/// One column per day: a short name, then that day's clock.
public enum BriefingWeek {
    /// The short name of a weekday, where 1 is Sunday.
    public static func abbreviation(_ weekday: Int) -> String {
        switch weekday {
        case 2: Strings.General.mo
        case 3: Strings.General.tu
        case 4: Strings.General.we
        case 5: Strings.General.th
        case 6: Strings.General.fr
        case 7: Strings.General.sa
        case 1: Strings.General.su
        default: ""
        }
    }

    /// A day without a stored flag stays on, as the old week of clocks did.
    public static func isSelected(weekday: Int, flags: [Int: Bool]) -> Bool {
        flags[weekday] ?? true
    }

    /// Says whether a briefing is sent on that weekday.
    public static func delivers(master: Bool, weekday: Int, flags: [Int: Bool]) -> Bool {
        master && isSelected(weekday: weekday, flags: flags)
    }
}
