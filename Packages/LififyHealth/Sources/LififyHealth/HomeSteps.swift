import Foundation
import LififyCore

/// The step figures of the Home activity card: always the selected day, and in month mode also the
/// month's total and its daily average.
public struct HomeStepFigures: Equatable, Sendable {
    /// The steps of the selected day.
    public let day: Int
    /// The steps of the whole month; only in month mode.
    public let monthTotal: Int?
    /// The average per day of the month; only in month mode, over its finished days with data.
    public let monthAverage: Int?

    /// Creates the figures.
    public init(day: Int, monthTotal: Int?, monthAverage: Int?) {
        self.day = day
        self.monthTotal = monthTotal
        self.monthAverage = monthAverage
    }
}

/// Builds the ``HomeStepFigures`` from the daily step values.
public enum HomeSteps {
    /// The figures of the selected day and, in month mode, of its month.
    ///
    /// The average follows ``StepStats/range(_:from:to:now:calendar:)``: it counts days with data and
    /// leaves out today, whose count is still growing, so it is not dragged down during the day.
    ///
    /// - Parameters:
    ///   - values: The daily step values in any order.
    ///   - selected: The selected day.
    ///   - mode: The Home mode; only `.month` adds the month figures.
    ///   - now: The current time.
    ///   - calendar: The calendar of the days.
    public static func figures(
        _ values: [HealthDayValue],
        selected: Date,
        mode: HomeCalendarMode,
        now: Date,
        calendar: Calendar = .current
    ) -> HomeStepFigures {
        let start = calendar.startOfDay(for: selected)
        let next = calendar.date(byAdding: .day, value: 1, to: start) ?? start
        let day = StepStats.range(values, from: start, to: next, now: now, calendar: calendar).total
        guard mode == .month,
              let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: selected)),
              let monthEnd = calendar.date(byAdding: .month, value: 1, to: monthStart)
        else { return HomeStepFigures(day: day, monthTotal: nil, monthAverage: nil) }
        let month = StepStats.range(values, from: monthStart, to: monthEnd, now: now, calendar: calendar)
        return HomeStepFigures(day: day, monthTotal: month.total, monthAverage: month.average)
    }
}
