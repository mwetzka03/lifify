import Foundation

/// The views of the Home calendar: a single day (the default), a week strip, or a month grid.
/// The selected day's content shows below the strip or the grid, and alone in day mode.
public enum HomeCalendarMode: String, CaseIterable, Identifiable, Sendable {
    case day
    case week
    case month

    public var id: String { rawValue }

    /// The settings key of the mode Home opens in.
    public nonisolated static let defaultKey = "lifify.home.defaultMode"

    /// The mode Home opens in when the person chose none: the week.
    public static let fallback: HomeCalendarMode = .week

    /// The mode Home opens in: the one chosen in Settings, the week without a choice.
    public static var `default`: HomeCalendarMode {
        AppDefaults.store.string(forKey: defaultKey).flatMap(HomeCalendarMode.init(rawValue:)) ?? fallback
    }

    /// The picker label.
    public var label: String {
        switch self {
        case .day: Strings.General.day
        case .week: Strings.General.week
        case .month: Strings.General.month
        }
    }
}

/// One tile of the month grid.
public struct HomeCalendarDay: Equatable, Sendable {
    public let date: Date
    /// Whether the day belongs to the shown month; the others only fill the first and last week.
    public let isInMonth: Bool

    public init(date: Date, isInMonth: Bool) {
        self.date = date
        self.isInMonth = isInMonth
    }
}

/// What a day holds, for the dots under it.
public struct HomeDayMarks: Equatable, Sendable {
    public var hasEvents: Bool
    public var hasChallenges: Bool

    public init(hasEvents: Bool, hasChallenges: Bool) {
        self.hasEvents = hasEvents
        self.hasChallenges = hasChallenges
    }

    /// Whether the day has anything to show.
    public var isEmpty: Bool { !hasEvents && !hasChallenges }
}

/// The date math of the Home calendar: weeks start on Monday, the month grid is filled to whole
/// weeks, and moving goes by a week or a month.
public enum HomeCalendar {
    /// A Gregorian calendar with Monday as the first weekday, in the device's time zone.
    public static var mondayCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }

    /// The seven days, Monday to Sunday, of the week that holds a date.
    public static func week(around date: Date, calendar: Calendar = mondayCalendar) -> [Date] {
        let day = calendar.startOfDay(for: date)
        let offset = (calendar.component(.weekday, from: day) - calendar.firstWeekday + 7) % 7
        guard let monday = calendar.date(byAdding: .day, value: -offset, to: day) else { return [day] }
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: monday) }
    }

    /// The month as whole weeks: leading days of the month before and trailing days of the month
    /// after, so every row has seven tiles.
    public static func monthGrid(around date: Date, calendar: Calendar = mondayCalendar) -> [HomeCalendarDay] {
        guard let first = calendar.date(from: calendar.dateComponents([.year, .month], from: date)),
              let dayCount = calendar.range(of: .day, in: .month, for: first)?.count,
              let last = calendar.date(byAdding: .day, value: dayCount - 1, to: first)
        else { return week(around: date, calendar: calendar).map { HomeCalendarDay(date: $0, isInMonth: true) } }
        let start = week(around: first, calendar: calendar).first ?? first
        let end = week(around: last, calendar: calendar).last ?? last
        var days: [HomeCalendarDay] = []
        var day = start
        while day <= end {
            days.append(HomeCalendarDay(date: day, isInMonth: calendar.isDate(day, equalTo: first, toGranularity: .month)))
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return days
    }

    /// The selected day after a step: a day, the same weekday a week later or earlier, or the same day
    /// of the month (clamped to the month's length) a month later or earlier.
    public static func move(_ date: Date, mode: HomeCalendarMode, by steps: Int, calendar: Calendar = mondayCalendar) -> Date {
        let component: Calendar.Component
        switch mode {
        case .day: component = .day
        case .week: component = .weekOfYear
        case .month: component = .month
        }
        return calendar.date(byAdding: component, value: steps, to: date) ?? date
    }

    /// The marks of each given day, keyed by the start of the day.
    ///
    /// - Parameters:
    ///   - days: The days to look at.
    ///   - hasEvents: Whether a day has calendar events.
    ///   - hasChallenges: Whether a day has challenges.
    public static func marks(
        for days: [Date],
        calendar: Calendar = mondayCalendar,
        hasEvents: (Date) -> Bool,
        hasChallenges: (Date) -> Bool
    ) -> [Date: HomeDayMarks] {
        var result: [Date: HomeDayMarks] = [:]
        for day in days {
            let start = calendar.startOfDay(for: day)
            result[start] = HomeDayMarks(hasEvents: hasEvents(start), hasChallenges: hasChallenges(start))
        }
        return result
    }

    /// Whether the day content slides in from the right: true when the new day is later.
    public static func slidesForward(from old: Date, to new: Date) -> Bool { new >= old }

    /// The step a horizontal drag stands for: 1 after a swipe to the left, -1 after one to the right,
    /// nil when the drag is too short or more vertical than horizontal (so scrolling stays scrolling).
    public static func swipeStep(width: Double, height: Double) -> Int? {
        guard abs(width) > 48, abs(width) > abs(height) * 1.5 else { return nil }
        return width < 0 ? 1 : -1
    }
}
