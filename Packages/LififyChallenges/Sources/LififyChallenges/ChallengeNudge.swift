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

    public init(id: String, title: String, body: String, fire: Date) {
        self.id = id
        self.title = title
        self.body = body
        self.fire = fire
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

    /// Creates an item. Without an own evening text the reminder says the challenge is open.
    public init(id: UUID, title: String, clocks: [NudgeClock], eveningTitle: String? = nil, eveningBody: String? = nil) {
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
            L("Da fehlt noch was 👀", "Something's missing 👀"),
            L("Noch nicht abgehakt? 🙃", "Not checked yet? 🙃"),
            L("Kurz vor Feierabend ✅", "Nearly done for today ✅")
        ], seed: seed)
    }

    /// The evening text of a challenge still open; it always names the challenge.
    public static func openBody(_ title: String, seed: String) -> String {
        NoticeVoice.pick([
            L("\(title) schaut dich erwartungsvoll an. Ein Haken und der Abend gehört dir.",
              "\(title) is looking at you hopefully. One check and the evening is yours."),
            L("\(title) wartet noch auf den Haken. Du schaffst das heute noch.",
              "\(title) still waits for its check. You can still do it today."),
            L("Heute noch offen: \(title). Ein kleiner Schritt, ein großer Haken.",
              "Still open today: \(title). One small step, one big check.")
        ], seed: seed)
    }

    /// One evening nudge, plus each linked clock that is not the same minute.
    public static func requests(days: [ChallengeNudgeDay], now: Date, calendar: Calendar) -> [ChallengeNudgeRequest] {
        var result: [ChallengeNudgeRequest] = []
        for plan in days {
            let stamp = dayStamp(plan.day, calendar: calendar)
            for item in plan.items {
                if let fire = fire(on: plan.day, clock: evening, calendar: calendar), fire > now {
                    result.append(ChallengeNudgeRequest(
                        id: "\(nudgePrefix)evening.\(item.id.uuidString).\(stamp)",
                        title: item.eveningTitle ?? openTitle(seed: stamp + item.title),
                        body: item.eveningBody ?? openBody(item.title, seed: stamp + item.title),
                        fire: fire
                    ))
                }
                var seen: Set<NudgeClock> = []
                for clock in item.clocks where clock != evening && seen.insert(clock).inserted {
                    guard let fire = fire(on: plan.day, clock: clock, calendar: calendar), fire > now else { continue }
                    let time = String(format: "%02d:%02d", clock.hour, clock.minute)
                    result.append(ChallengeNudgeRequest(
                        id: "\(nudgePrefix)clock.\(item.id.uuidString).\(stamp).\(clock.hour).\(clock.minute)",
                        title: L("Es ist soweit ⏰", "It's time ⏰"),
                        body: L(
                            "\(item.title) steht für \(time) an. Jetzt anfangen, später freuen.",
                            "\(item.title) is up at \(time). Start now, smile later."
                        ),
                        fire: fire
                    ))
                }
            }
        }
        return result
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
            title: L("🔥 Deine Serie wackelt", "🔥 Your streak is wobbling"),
            body: L(
                "\(title): \(streak) in Folge. Ein Haken heute, sonst geht die Flamme aus.",
                "\(title): \(streak) in a row. One check today, or the flame goes out."
            ),
            fire: fire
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
    public static func title() -> String { L("Alles Gute! 🎂", "Happy birthday! 🎂") }

    /// The notification text.
    public static func body() -> String {
        L("500 Coins als Geschenk liegen bereit. Feier schön!", "500 coins are waiting as a gift. Enjoy your day!")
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
