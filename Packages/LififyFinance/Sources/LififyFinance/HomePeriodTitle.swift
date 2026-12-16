import Foundation
import LififyCore

/// The period shown large on Home: Lifify's Home period as chosen in setup.
public enum HomePeriodTitle {
    /// The label of the period that holds a day.
    ///
    /// With salary periods the label is the date range of the salary period that holds the day, so
    /// browsing to another week or month shows the period of that day. With calendar months, or when
    /// no salary period holds the day (for example without bookings), it is month and year.
    ///
    /// - Parameters:
    ///   - day: The selected day.
    ///   - mode: The raw value of the stored ``DashboardPeriodMode``.
    ///   - periods: The finance periods, as ``FinancePeriods/all(entries:forecasts:accounts:)`` returns them.
    public static func label(for day: Date, mode: String, periods: [ForecastPeriod]) -> String {
        guard DashboardPeriodMode(rawValue: mode) == .salaryPeriod,
              let period = periods.first(where: { $0.contains(day) })
        else { return AppDate.monthYear(day) }
        return AppDate.range(from: period.start, to: period.end)
    }
}
