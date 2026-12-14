import Foundation
import LififyCore

/// The goal per week of a weekly challenge, such as three trainings.
///
/// Past training events without a training are deleted from the calendar (`WorkoutCalendarSync`),
/// so counting a past week's events would leave a missed week with no goal and the streak would
/// never break. The goal is therefore fixed per challenge: typed by hand, or read from the
/// schedule (the chosen weekdays, else the linked events of a coming or past week).
@MainActor
public enum WeeklyTarget {
    /// The goal typed by hand, if any.
    public static func manual(for challengeID: UUID) -> Int? {
        LinkTable.map(.weeklyTarget)[challengeID.uuidString].flatMap(Int.init).flatMap { $0 > 0 ? $0 : nil }
    }

    /// Stores the goal typed by hand; nil or 0 goes back to the automatic goal.
    public static func setManual(_ count: Int?, for challengeID: UUID) {
        let value = count.flatMap { $0 > 0 ? String(min($0, 7)) : nil }
        LinkTable.set(.weeklyTarget, key: challengeID.uuidString, value: value)
    }

    /// The goal read from the schedule: the most linked events in one week, else the chosen weekdays.
    /// The events come first, since only the direct link sets the streak goal (a confirmed rule).
    ///
    /// - Parameters:
    ///   - weekdays: The challenge's chosen weekdays.
    ///   - eventDates: The start dates of the events linked to the challenge.
    ///   - calendar: The calendar that sets the weeks.
    /// - Returns: The goal, or nil when the schedule gives none.
    public static func automatic(weekdays: Set<Int>, eventDates: [Date], calendar: Calendar = .current) -> Int? {
        var perWeek: [Date: Int] = [:]
        var mondays = calendar
        mondays.firstWeekday = 2
        for date in eventDates {
            guard let week = mondays.dateInterval(of: .weekOfYear, for: date)?.start else { continue }
            perWeek[week, default: 0] += 1
        }
        if let busiest = perWeek.values.max() { return min(busiest, 7) }
        return weekdays.isEmpty ? nil : weekdays.count
    }

    /// The goal of one week: the full goal, fewer in a first week that starts late or a week with
    /// paused days, as only the days left can hold trainings.
    ///
    /// - Parameters:
    ///   - target: The goal of a full week.
    ///   - openDays: The days of the week that count (not before the start, not paused).
    ///   - weekdays: The chosen weekdays; with them only those days hold trainings.
    ///   - calendar: The calendar for weekdays.
    /// - Returns: How many check-offs the week needs.
    public static func quota(target: Int, openDays: [Date], weekdays: Set<Int>, calendar: Calendar = .current) -> Int {
        guard openDays.count < 7 else { return target }
        if !weekdays.isEmpty {
            return min(target, openDays.filter { weekdays.contains(calendar.component(.weekday, from: $0)) }.count)
        }
        return min(target, Int((Double(target * openDays.count) / 7).rounded(.up)))
    }
}
