import Foundation

/// Which bookings Home lists: always those of the selected day, in every mode.
public enum HomeBookings {
    /// The bookings of one day, newest first.
    ///
    /// - Parameters:
    ///   - entries: All bookings.
    ///   - day: The selected day.
    ///   - calendar: The calendar that defines the day.
    public static func entries(_ entries: [LedgerEntry], on day: Date, calendar: Calendar = .current) -> [LedgerEntry] {
        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        return entries.filter { $0.date >= start && $0.date < end }.sorted { $0.date > $1.date }
    }
}
