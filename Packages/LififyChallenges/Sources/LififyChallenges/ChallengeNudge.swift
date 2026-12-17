import Foundation
import LififyCore

/// A time of day for a reminder.
public struct NudgeClock: Equatable, Hashable, Sendable {
    public var hour: Int
    public var minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = hour
        self.minute = minute
    }
}

/// One reminder to schedule.
public struct ChallengeNudgeRequest: Equatable, Identifiable {
    public var id: String
    public var title: String
    public var body: String
    public var fire: Date
    /// What the reminder is for; the planner moves it by this kind.
    public var kind: NoticeKind

    public init(id: String, title: String, body: String, fire: Date, kind: NoticeKind = .openChallenge) {
        self.id = id
        self.title = title
        self.body = body
        self.fire = fire
        self.kind = kind
    }
}

/// The challenges of one day.
public struct ChallengeNudgeDay: Equatable {
    public var day: Date
    public var items: [ChallengeNudgeItem]

    public init(day: Date, items: [ChallengeNudgeItem]) {
        self.day = day
        self.items = items
    }
}

/// A challenge, reduced for planning reminders.
public struct ChallengeNudgeItem: Equatable, Identifiable {
    public var id: UUID
    public var title: String
    public var clocks: [NudgeClock]
    /// Replaces the plain evening reminder, for example with the day's calories.
    public var eveningTitle: String?
    public var eveningBody: String?
    /// A sport challenge: its clock reminder comes shortly before the linked event, not at its start.
    public var isSport: Bool

    /// Creates an item. Without an own evening text the reminder says the challenge is open.
    public init(
        id: UUID,
        title: String,
        clocks: [NudgeClock],
        eveningTitle: String? = nil,
        eveningBody: String? = nil,
        isSport: Bool = false
    ) {
        self.isSport = isSport
        self.id = id
        self.title = title
        self.clocks = clocks
        self.eveningTitle = eveningTitle
        self.eveningBody = eveningBody
    }
}

/// Evening nudge, clock-time nudge, and the last-day streak warning.
/// The plan only builds requests. It does not read or write stored data.
public enum ChallengeNudgePlan {
    public static let nudgePrefix = "lifify.nudge."
    public static let birthdayPrefix = "lifify.birthday."
    public static let evening = NudgeClock(hour: 20, minute: 0)
    public static let streakHour = 18
    /// How long before its linked event a sport reminder comes.
    public static let sportLeadMinutes = 15

    /// Lists the distinct times of the given starts.
    public static func clocks(from starts: [Date], calendar: Calendar) -> [NudgeClock] {
        var seen: [NudgeClock] = []
        for start in starts {
            let clock = NudgeClock(
                hour: calendar.component(.hour, from: start),
                minute: calendar.component(.minute, from: start)
            )
            if !seen.contains(clock) { seen.append(clock) }
        }
        return seen
    }

    /// The evening title of a challenge still open, rotating by day.
    public static func openTitle(seed: String) -> String {
        NoticeVoice.pick([
            Strings.Challenges.somethingSMissing,
            Strings.Challenges.notCheckedYet,
            Strings.Challenges.nearlyDoneForToday
        ], seed: seed)
    }

    /// The evening text of a challenge still open; it always names the challenge.
    public static func openBody(_ title: String, seed: String) -> String {
        NoticeVoice.pick([
            Strings.Challenges.isLookingAtYouHopefullyOne(title),
            Strings.Challenges.stillWaitsForItsCheckYou(title),
            Strings.Challenges.stillOpenTodayOneSmallStep(title)
        ], seed: seed)
    }

    /// One evening nudge, plus each linked clock that is not the same minute.
    public static func requests(days: [ChallengeNudgeDay], now: Date, calendar: Calendar, rules: NoticeRules = .standard) -> [ChallengeNudgeRequest] {
        var result: [ChallengeNudgeRequest] = []
        for plan in days {
            let stamp = dayStamp(plan.day, calendar: calendar)
            for item in plan.items {
                if let fire = fire(on: plan.day, clock: evening, calendar: calendar), fire > now {
                    result.append(ChallengeNudgeRequest(
                        id: "\(nudgePrefix)evening.\(item.id.uuidString).\(stamp)",
                        title: item.eveningTitle ?? openTitle(seed: stamp + item.title),
                        body: item.eveningBody ?? openBody(item.title, seed: stamp + item.title),
                        fire: fire,
                        kind: item.eveningTitle == nil ? .openChallenge : .daySummary
                    ))
                }
                var seen: Set<NudgeClock> = []
                for clock in item.clocks where clock != evening && seen.insert(clock).inserted {
                    guard let start = fire(on: plan.day, clock: clock, calendar: calendar),
                          let request = clockRequest(item, clock: clock, start: start, stamp: stamp, now: now, calendar: calendar, rules: rules)
                    else { continue }
                    result.append(request)
                }
            }
        }
        return result
    }

    /// The reminder of a linked event: at its start, or for sport shortly before it.
    ///
    /// A sport reminder whose lead time falls into the person's quiet hours (default 00:00 to 06:00) comes the evening before instead.
    private static func clockRequest(
        _ item: ChallengeNudgeItem,
        clock: NudgeClock,
        start: Date,
        stamp: String,
        now: Date,
        calendar: Calendar,
        rules: NoticeRules
    ) -> ChallengeNudgeRequest? {
        var time = start
        var kind = NoticeKind.userTimed
        if item.isSport {
            time = start.addingTimeInterval(-Double(sportLeadMinutes) * 60)
            kind = .beforeEvent
            if rules.isQuiet(hour: calendar.component(.hour, from: time)) {
                time = calendar.date(byAdding: .day, value: -1, to: start).flatMap { fire(on: $0, clock: evening, calendar: calendar) } ?? time
                kind = .openChallenge
            }
        }
        guard time > now else { return nil }
        return ChallengeNudgeRequest(
            id: "\(nudgePrefix)clock.\(item.id.uuidString).\(stamp).\(clock.hour).\(clock.minute)",
            title: Strings.Challenges.itSTime,
            body: Strings.Challenges.isUpAtStartNowSmile(item.title, String(format: "%02d:%02d", clock.hour, clock.minute)),
            fire: time,
            kind: kind
        )
    }

    /// Weeks run Monday through Sunday, the same split the streak uses.
    public static func endsToday(recurrence: ChallengeRecurrence, on date: Date, calendar: Calendar) -> Bool {
        let day = calendar.startOfDay(for: date)
        switch recurrence {
        case .daily:
            return true
        case .weekly:
            return calendar.component(.weekday, from: day) == 1
        case .monthly:
            guard let range = calendar.range(of: .day, in: .month, for: day) else { return false }
            return calendar.component(.day, from: day) == range.count
        case .yearly:
            let parts = calendar.dateComponents([.month, .day], from: day)
            return parts.month == 12 && parts.day == 31
        case .none, .irregular:
            return false
        }
    }

    /// Builds the warning before a streak breaks.
    public static func streakWarning(
        id: UUID,
        title: String,
        streak: Int,
        atRisk: Bool,
        recurrence: ChallengeRecurrence,
        on date: Date,
        now: Date,
        calendar: Calendar
    ) -> ChallengeNudgeRequest? {
        guard atRisk, streak > 0, endsToday(recurrence: recurrence, on: date, calendar: calendar) else { return nil }
        let clock = NudgeClock(hour: streakHour, minute: 0)
        guard let fire = fire(on: date, clock: clock, calendar: calendar), fire > now else { return nil }
        return ChallengeNudgeRequest(
            id: "\(nudgePrefix)streak.\(id.uuidString).\(dayStamp(date, calendar: calendar))",
            title: Strings.Challenges.yourStreakIsWobbling,
            body: Strings.Challenges.inARowOneCheckToday(title, streak),
            fire: fire,
            kind: .streakWarning
        )
    }

    /// Combines a day with a time.
    private static func fire(on day: Date, clock: NudgeClock, calendar: Calendar) -> Date? {
        calendar.date(bySettingHour: clock.hour, minute: clock.minute, second: 0, of: day)
    }

    /// Formats a day for reminder IDs.
    private static func dayStamp(_ day: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: day)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}

/// The birthday notification.
public enum BirthdayCheer {
    public static let fireHour = 9
    public static let fireMinute = 0

    /// The notification title.
    public static func title() -> String { Strings.Challenges.happyBirthday }

    /// The notification text.
    public static func body() -> String {
        Strings.Challenges.n500CoinsAreWaitingAsA
    }

    /// The next observed birthday at 9:00 that is still ahead and not already awarded.
    public static func nextFire(birth: Birthday, awardedYear: Int?, now: Date, calendar: Calendar) -> Date? {
        let startYear = calendar.component(.year, from: now)
        guard let born = BirthdayBonus.observed(birth: birth, in: birth.year, calendar: calendar) else { return nil }
        for year in startYear...(startYear + 1) {
            if awardedYear == year { continue }
            guard let observed = BirthdayBonus.observed(birth: birth, in: year, calendar: calendar),
                  observed >= born
            else { continue }
            guard let fire = calendar.date(bySettingHour: fireHour, minute: fireMinute, second: 0, of: observed),
                  fire > now
            else { continue }
            return fire
        }
        return nil
    }
}
