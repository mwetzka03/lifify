import Foundation
import LififyCore

/// How many exceptions an abstinence allows per week or month, so an exception stays rare.
/// The count starts again with each calendar week (Monday) or month; without a limit any number
/// can be bought, as before.
public struct AbstinenceExceptionLimit: Equatable, Sendable {
    /// The span a limit counts in.
    public enum Span: String, CaseIterable, Sendable {
        case week, month

        /// "pro Woche" or "pro Monat".
        public var label: String {
            self == .week ? Strings.Challenges.perWeek : Strings.Challenges.perMonth
        }
    }

    public var count: Int
    public var span: Span

    public init(count: Int, span: Span) {
        self.count = count
        self.span = span
    }

    /// The span around a moment: Monday to Monday, or the calendar month.
    public func interval(around date: Date, calendar: Calendar = .current) -> DateInterval {
        var calendar = calendar
        calendar.firstWeekday = 2
        let component: Calendar.Component = span == .week ? .weekOfYear : .month
        return calendar.dateInterval(of: component, for: date) ?? DateInterval(start: date, duration: 0)
    }

    /// How many more exceptions the span allows.
    ///
    /// - Parameters:
    ///   - exceptions: The dates of the exceptions taken so far.
    ///   - date: Now.
    /// - Returns: The exceptions left in the running span, never below 0.
    public func remaining(after exceptions: [Date], on date: Date, calendar: Calendar = .current) -> Int {
        let span = interval(around: date, calendar: calendar)
        let used = exceptions.filter { span.start <= $0 && $0 < span.end }.count
        return max(0, count - used)
    }
}

@MainActor
public extension AbstinenceExceptionLimit {
    /// The limit of an abstinence, if one is set.
    static func limit(for challengeID: UUID) -> AbstinenceExceptionLimit? {
        guard let raw = LinkTable.map(.abstinenceExceptionLimit)[challengeID.uuidString] else { return nil }
        let parts = raw.split(separator: "/")
        guard parts.count == 2, let count = Int(parts[0]), count > 0, let span = Span(rawValue: String(parts[1])) else { return nil }
        return AbstinenceExceptionLimit(count: count, span: span)
    }

    /// Stores a limit; nil allows any number.
    static func set(_ limit: AbstinenceExceptionLimit?, for challengeID: UUID) {
        let value = limit.flatMap { $0.count > 0 ? "\($0.count)/\($0.span.rawValue)" : nil }
        LinkTable.set(.abstinenceExceptionLimit, key: challengeID.uuidString, value: value)
    }

    /// The exceptions left for the abstinence a reward belongs to; nil when the reward is no
    /// exception or its abstinence has no limit.
    static func remaining(forReward rewardID: UUID, now: Date = AppClock.now) -> Int? {
        guard let challengeID = AbstinenceSettings.rewardLink(for: rewardID),
              let limit = limit(for: challengeID)
        else { return nil }
        return limit.remaining(after: AbstinenceSettings.exceptions(for: challengeID).map(\.date), on: now)
    }

    /// "Noch 2 von 3 diese Woche" for a reward that is an exception with a limit, and whether none
    /// is left; nil otherwise.
    static func leftText(forReward rewardID: UUID, now: Date = AppClock.now) -> (text: String, isUsedUp: Bool)? {
        guard let challengeID = AbstinenceSettings.rewardLink(for: rewardID),
              let limit = limit(for: challengeID),
              let left = remaining(forReward: rewardID, now: now)
        else { return nil }
        let text = limit.span == .week
            ? Strings.Challenges.exceptionsLeftThisWeek(left, limit.count)
            : Strings.Challenges.exceptionsLeftThisMonth(left, limit.count)
        return (text, left == 0)
    }
}
