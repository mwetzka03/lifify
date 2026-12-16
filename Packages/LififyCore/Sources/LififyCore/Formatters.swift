import Foundation

/// Formats and parses amounts stored as whole cents.
public enum Money {
    /// Formats cents as a euro amount.
    public static func string(cents: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: AppDefaults.store.string(forKey: "appLanguage") == "en" ? "en_US" : "de_DE")
        return formatter.string(from: NSNumber(value: Double(cents) / 100)) ?? "\(Double(cents) / 100)"
    }

    /// Formats cents for an input field, such as "12,50", which ``cents(from:)`` reads back.
    public static func inputText(cents: Int) -> String {
        let sign = cents < 0 ? "-" : ""
        let value = abs(cents)
        return "\(sign)\(value / 100),\(String(format: "%02d", value % 100))"
    }

    /// Formats cents with a plus sign for positive amounts.
    public static func signed(cents: Int) -> String {
        cents > 0 ? "+\(string(cents: cents))" : string(cents: cents)
    }

    /// Parses a typed amount. The last comma or dot is the decimal separator.
    ///
    /// - Parameter text: The input, with or without a euro sign.
    /// - Returns: The amount in cents, or `nil` when it is not a number.
    public static func cents(from text: String) -> Int? {
        let cleaned = text
            .replacingOccurrences(of: "€", with: "")
            .replacingOccurrences(of: " ", with: "")
        let comma = cleaned.lastIndex(of: ",")
        let dot = cleaned.lastIndex(of: ".")
        let decimalSeparator: String.Index?
        if let comma, let dot {
            decimalSeparator = max(comma, dot)
        } else {
            decimalSeparator = comma ?? dot
        }
        let normalized: String
        if let decimalSeparator {
            let whole = cleaned[..<decimalSeparator].replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: "")
            let fraction = cleaned[cleaned.index(after: decimalSeparator)...]
            normalized = "\(whole).\(fraction)"
        } else {
            normalized = cleaned
        }
        guard let value = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")) else { return nil }
        return NSDecimalNumber(decimal: value * 100).intValue
    }
}

/// Formats dates in the app's language.
public enum AppDate {
    public static var isGerman: Bool {
        AppDefaults.store.string(forKey: "appLanguage") != "en"
    }

    public static var locale: Locale {
        Locale(identifier: isGerman ? "de_DE" : "en_US")
    }

    public static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }

    /// Formats a date with a custom pattern.
    public static func string(_ date: Date, format: String) -> String {
        formatter(format: format, locale: locale).string(from: date)
    }

    private static let formatterLock = NSLock()
    nonisolated(unsafe) private static var formatters: [String: DateFormatter] = [:]

    /// A formatter per pattern, language, and time zone, kept because creating one is costly and
    /// lists format many dates while they draw. Formatting with a shared formatter is thread-safe.
    private static func formatter(format: String, locale: Locale) -> DateFormatter {
        let key = "\(format)|\(locale.identifier)|\(TimeZone.autoupdatingCurrent.identifier)"
        formatterLock.lock()
        defer { formatterLock.unlock() }
        if let known = formatters[key] { return known }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.dateFormat = format
        formatters[key] = formatter
        return formatter
    }

    /// The full numeric date.
    public static func numeric(_ date: Date) -> String {
        string(date, format: isGerman ? "dd.MM.yyyy" : "MMM d, yyyy")
    }

    /// The full numeric date with the time, such as "16.12.2026 21:11".
    public static func numericWithTime(_ date: Date) -> String {
        string(date, format: isGerman ? "dd.MM.yyyy HH:mm" : "MMM d, yyyy h:mm a")
    }

    /// The day of the month.
    public static func day(_ date: Date) -> String {
        String(calendar.component(.day, from: date))
    }

    /// The date without a year.
    public static func numericShort(_ date: Date) -> String {
        string(date, format: isGerman ? "dd.MM." : "MMM d")
    }

    /// The full weekday name.
    public static func weekdayWide(_ date: Date) -> String {
        string(date, format: "EEEE")
    }

    /// The short weekday name.
    public static func weekdayShort(_ date: Date) -> String {
        string(date, format: "EEE")
    }

    /// The weekday with the date.
    public static func weekdayAndNumeric(_ date: Date) -> String {
        isGerman ? "\(weekdayWide(date)), \(numeric(date))" : string(date, format: "EEEE, MMM d, yyyy")
    }

    /// The month and year.
    public static func monthYear(_ date: Date) -> String {
        string(date, format: "MMMM yyyy")
    }

    /// The day and month.
    public static func dayMonth(_ date: Date) -> String {
        isGerman ? numericShort(date) : string(date, format: "MMM d")
    }

    /// A date range.
    public static func range(from start: Date, to end: Date) -> String {
        "\(numeric(start)) – \(numeric(end))"
    }

    /// The time in 24-hour format.
    public static func time(_ date: Date) -> String {
        string(date, format: "HH:mm")
    }

    public static var veryShortWeekdaysMondayFirst: [String] {
        let symbols = calendar.veryShortWeekdaySymbols
        guard symbols.count == 7 else { return symbols }
        return Array(symbols[1...]) + [symbols[0]]
    }
}

/// Date helpers for storage keys.
///
/// The keys are built from calendar components instead of a `DateFormatter`: they are read for
/// every booking, price, and check-off, and creating a formatter each time made the start slow.
extension Date {
    /// The Gregorian calendar in the device's time zone, which every key is written in.
    private static let keyCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }()

    /// The month as `yyyy-MM`.
    public var monthKey: String {
        let parts = Date.keyCalendar.dateComponents([.year, .month], from: self)
        return Date.padded(parts.year ?? 0, 4) + "-" + Date.padded(parts.month ?? 0, 2)
    }

    /// The start of the day a `yyyy-MM-dd` key names, or `nil` for another text.
    public init?(dayKey: String) {
        let parts = dayKey.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
              let date = Date.keyCalendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
        else { return nil }
        self = date
    }

    /// The day as `yyyy-MM-dd`.
    public var dayKey: String {
        let parts = Date.keyCalendar.dateComponents([.year, .month, .day], from: self)
        return Date.padded(parts.year ?? 0, 4) + "-" + Date.padded(parts.month ?? 0, 2) + "-" + Date.padded(parts.day ?? 0, 2)
    }

    /// A number with leading zeros up to the given width.
    private static func padded(_ value: Int, _ width: Int) -> String {
        let digits = String(value)
        return digits.count >= width ? digits : String(repeating: "0", count: width - digits.count) + digits
    }
}
