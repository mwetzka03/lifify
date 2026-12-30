import Foundation
import LififyCore

/// Moves the planned pay days of the primary income to the days the salary was really booked.
///
/// A salary period starts on the pay day. The plan (for example "last bank day") is only a guess:
/// when the money arrives earlier or later, the period follows the real booking. Without a real
/// booking nothing moves, so a forecast never shifts a period.
@MainActor
public enum SalaryPaydays {
    /// How far a booking may lie from the planned day and still count as that month's salary.
    public static let windowDays = 10

    /// The days on which income bookings assigned to the primary income arrived, up to today.
    ///
    /// Only bookings assigned to the primary income count (by sender IBAN at import or by hand).
    /// Refunds and bookings in the future are ignored.
    public static func bookedDays(for primary: IncomeForecast, entries: [LedgerEntry], now: Date = FinanceClock.now) -> [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let assigned = IncomeAssignmentStore.entryAssignments()
        let id = primary.id.uuidString
        return entries
            .filter { $0.kind == .income && assigned[$0.id.uuidString] == id && !BookingClassification.isRefund($0) }
            .map { calendar.startOfDay(for: $0.date) }
            .filter { $0 <= today }
            .sorted()
    }

    /// Replaces each planned day by the first real payment close to it.
    ///
    /// - Parameters:
    ///   - planned: The planned pay days, ascending and distinct.
    ///   - booked: The days real salary arrived, ascending.
    ///   - windowDays: The largest distance in days. It shrinks so neighbouring days never cross.
    /// - Returns: Ascending distinct days: the real day where a payment was found, else the planned one.
    ///   Only the first payment per planned day counts, so a second payment of the same sender
    ///   (a bonus after the salary) changes nothing. A bonus *before* the salary would start the period.
    public static func adjust(planned: [Date], booked: [Date], windowDays: Int = windowDays) -> [Date] {
        guard !booked.isEmpty else { return planned }
        var used = Set<Date>()
        var result: [Date] = []
        for (index, day) in planned.enumerated() {
            let limit = window(at: index, in: planned, maxDays: windowDays)
            let match = booked.first { !used.contains($0) && abs(dayDistance(day, $0)) <= limit }
            if let match { used.insert(match) }
            let chosen = match ?? day
            if let last = result.last, chosen <= last { continue }
            result.append(chosen)
        }
        return result
    }

    /// The pay days of the primary income with real payments applied.
    public static func effectiveDays(
        of primary: IncomeForecast, entries: [LedgerEntry], from floor: Date, through horizon: Date
    ) -> [Date] {
        let planned = FinanceService.salaryDays(of: primary, from: floor, through: horizon)
        return adjust(planned: planned, booked: bookedDays(for: primary, entries: entries))
    }

    /// Half the gap to the nearest planned neighbour, so adjusted days stay in order.
    private static func window(at index: Int, in planned: [Date], maxDays: Int) -> Int {
        var gaps: [Int] = []
        if index > 0 { gaps.append(dayDistance(planned[index - 1], planned[index])) }
        if index + 1 < planned.count { gaps.append(dayDistance(planned[index], planned[index + 1])) }
        guard let smallest = gaps.min() else { return maxDays }
        return min(maxDays, max(0, (smallest - 1) / 2))
    }

    /// Whole days from one day to another.
    private static func dayDistance(_ from: Date, _ to: Date) -> Int {
        Calendar.current.dateComponents([.day], from: from, to: to).day ?? 0
    }
}
