import Foundation
import LififyCore

/// The "as of" line under the depot's net worth: the provider's quote times behind the prices.
public enum PriceTimeLine {
    /// The line for the oldest and the newest quote time of the last refresh.
    ///
    /// Two times in the same minute show one time, in the same day one date with two times, and on
    /// different days both full dates. One known time is shown alone; no time gives `nil`.
    ///
    /// - Parameters:
    ///   - oldest: The oldest quote time among the positions.
    ///   - newest: The newest quote time among the positions.
    /// - Returns: The localized line, or `nil` when neither time is known.
    public static func text(oldest: Date?, newest: Date?) -> String? {
        switch (oldest, newest) {
        case (nil, nil):
            return nil
        case let (one?, nil), let (nil, one?):
            return Strings.Finance.priceAsOf(AppDate.numericWithTime(one))
        case let (first?, last?):
            return range(from: min(first, last), to: max(first, last))
        }
    }

    /// The line for two known times, the earlier one first.
    ///
    /// - Parameters:
    ///   - first: The earlier time.
    ///   - last: The later time.
    /// - Returns: The localized line for the shortest form that is still exact.
    static func range(from first: Date, to last: Date) -> String {
        let calendar = AppDate.calendar
        if calendar.isDate(first, equalTo: last, toGranularity: .minute) {
            return Strings.Finance.priceAsOf(AppDate.numericWithTime(first))
        }
        if calendar.isDate(first, inSameDayAs: last) {
            return Strings.Finance.priceAsOfSameDay(AppDate.numericWithTime(first), AppDate.time(last))
        }
        return Strings.Finance.priceAsOfRange(AppDate.numericWithTime(first), AppDate.numericWithTime(last))
    }
}

extension MarketDataService {
    /// The "as of" line for the prices of the last refresh, or `nil` before the first one.
    public static var asOfLine: String? {
        PriceTimeLine.text(oldest: oldestQuoteTime, newest: lastQuoteTime)
    }
}
