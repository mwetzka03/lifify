import Foundation
import LififyCore

/// One day of the spending calendar.
public struct SpendingDay: Identifiable, Equatable {
    public var id: Date { date }
    /// The start of the day.
    public let date: Date
    /// What the day's expenses count after refunds, positive.
    public let cents: Int
    /// The shade from 0 (nothing spent) to 4 (among the costliest days of the month).
    public let level: Int
}

/// A month calendar with each day shaded by its spending.
///
/// A day's spending is the sum of its expenses after linked refunds, like the period review
/// counts them. The shade compares a day with the other spending days of the same month, by
/// quartile: a single rent day then does not pale every other day.
@MainActor
public enum SpendingCalendar {
    /// The days of a month with their spending and shade.
    ///
    /// - Parameters:
    ///   - month: Any moment in the month.
    ///   - entries: The bookings in scope (already filtered by account).
    ///   - calendar: The calendar that sets the days.
    /// - Returns: One entry per day of the month, in order.
    public static func days(in month: Date, entries: [LedgerEntry], calendar: Calendar = .current) -> [SpendingDay] {
        let dates = monthDays(of: month, calendar: calendar)
        let totals = dailyTotals(entries: entries, in: dates, calendar: calendar)
        let marks = quartiles(Array(totals.values).filter { $0 > 0 })
        return dates.map { day in
            let cents = totals[day] ?? 0
            return SpendingDay(date: day, cents: cents, level: level(cents, marks: marks))
        }
    }

    /// The expenses of one day, newest first.
    public static func expenses(on day: Date, entries: [LedgerEntry], calendar: Calendar = .current) -> [LedgerEntry] {
        entries
            .filter { $0.kind == .expense && calendar.isDate($0.date, inSameDayAs: day) }
            .sorted { $0.date > $1.date }
    }

    /// The first day of the month before or after, by `offset` months.
    public static func month(_ month: Date, movedBy offset: Int, calendar: Calendar = .current) -> Date {
        let start = calendar.dateInterval(of: .month, for: month)?.start ?? month
        return calendar.date(byAdding: .month, value: offset, to: start) ?? start
    }

    /// The starts of all days of a month.
    static func monthDays(of month: Date, calendar: Calendar) -> [Date] {
        guard let interval = calendar.dateInterval(of: .month, for: month),
              let count = calendar.range(of: .day, in: .month, for: month)?.count else { return [] }
        return (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: interval.start) }
    }

    /// The counted expense per day start, for the given days only.
    private static func dailyTotals(entries: [LedgerEntry], in days: [Date], calendar: Calendar) -> [Date: Int] {
        guard let first = days.first, let last = days.last,
              let end = calendar.date(byAdding: .day, value: 1, to: last) else { return [:] }
        var totals: [Date: Int] = [:]
        for entry in entries where entry.kind == .expense && entry.date >= first && entry.date < end {
            totals[calendar.startOfDay(for: entry.date), default: 0] += RefundLinkStore.countedExpenseCents(of: entry, entries: entries)
        }
        return totals
    }

    /// The 25 %, 50 %, and 75 % marks of the spending days, by nearest rank.
    public static func quartiles(_ values: [Int]) -> [Int] {
        let sorted = values.sorted()
        guard !sorted.isEmpty else { return [] }
        return [0.25, 0.5, 0.75].map { share in
            sorted[min(sorted.count - 1, Int((Double(sorted.count) * share).rounded(.up)) - 1)]
        }
    }

    /// The shade of an amount: 0 without spending, otherwise 1 plus the marks it is above.
    public static func level(_ cents: Int, marks: [Int]) -> Int {
        guard cents > 0 else { return 0 }
        return 1 + marks.filter { cents > $0 }.count
    }
}
