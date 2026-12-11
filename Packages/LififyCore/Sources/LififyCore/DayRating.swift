import Foundation
import SwiftData

/// How a day felt: mood and energy, each 1 (low) to 5 (high), set in the evening wrap-up.
///
/// The values only feed the insights; there is no history screen for them.
public struct DayRating: Codable, Equatable, Sendable {
    /// The day as `yyyy-MM-dd`.
    public var dayKey: String
    public var mood: Int?
    public var energy: Int?

    /// The lowest and highest rating.
    public static let range = 1...5

    /// Creates a rating; values outside 1–5 are dropped.
    public init(dayKey: String, mood: Int?, energy: Int?) {
        self.dayKey = dayKey
        self.mood = mood.flatMap { Self.range.contains($0) ? $0 : nil }
        self.energy = energy.flatMap { Self.range.contains($0) ? $0 : nil }
    }

    /// Whether neither value is set.
    public var isEmpty: Bool { mood == nil && energy == nil }
}

/// One stored day rating, keyed by its day.
@Model
public final class StoredDayRating: KeyedRecord {
    @Attribute(.unique) public var dayKey: String
    /// 0 means not rated, since an optional number column reads back unreliably in old stores.
    public var mood: Int
    public var energy: Int

    public var recordKey: String { dayKey }

    /// Stores a rating.
    public init(key: String, value: DayRating) {
        dayKey = key
        mood = value.mood ?? 0
        energy = value.energy ?? 0
    }

    /// Writes a changed rating into the row.
    public func update(to value: DayRating) {
        mood = value.mood ?? 0
        energy = value.energy ?? 0
    }

    /// The rating the row stands for.
    public var value: DayRating {
        DayRating(dayKey: dayKey, mood: mood == 0 ? nil : mood, energy: energy == 0 ? nil : energy)
    }
}

/// Stores the day ratings.
@MainActor
public enum DayRatingStore {
    /// The rating of a day, if any.
    public static func rating(on dayKey: String) -> DayRating? {
        RecordTable.map(StoredDayRating.self)[dayKey]
    }

    /// All ratings by day key.
    public static func all() -> [String: DayRating] {
        RecordTable.map(StoredDayRating.self)
    }

    /// Stores a rating; an empty one removes the day.
    public static func set(_ rating: DayRating) {
        RecordTable.set(StoredDayRating.self, key: rating.dayKey, value: rating.isEmpty ? nil : rating)
    }

    /// Removes all ratings.
    public static func reset() {
        RecordTable.replace(StoredDayRating.self, with: [:])
    }

    /// The ratings as JSON for a full or Health backup.
    public static func exportJSON() -> String {
        let ratings = all().values.sorted { $0.dayKey < $1.dayKey }
        guard let data = try? JSONEncoder().encode(ratings) else { return "[]" }
        return String(decoding: data, as: UTF8.self)
    }

    /// Replaces the ratings from a backup.
    public static func restore(json: String) {
        let ratings = (try? JSONDecoder().decode([DayRating].self, from: Data(json.utf8))) ?? []
        RecordTable.replace(StoredDayRating.self, with: Dictionary(ratings.filter { !$0.isEmpty }.map { ($0.dayKey, $0) }, uniquingKeysWith: { _, last in last }))
    }
}

/// The evening wrap-up's daily notice: off by default, at a chosen time, opening the wrap-up.
@MainActor
public enum EveningWrapUp {
    public nonisolated static let enabledKey = "lifify.wrapUp.enabled"
    public nonisolated static let hourKey = "lifify.wrapUp.hour"
    public nonisolated static let minuteKey = "lifify.wrapUp.minute"
    /// The route a tap on the notice opens.
    public nonisolated static let route = "wrapUp"
    static let noticeID = "lifify.wrapUp.daily"
    /// From this hour Home offers the wrap-up without a notice.
    public nonisolated static let homeHour = 18

    /// Whether the daily notice is on.
    public static var isEnabled: Bool { AppDefaults.store.bool(forKey: enabledKey) }

    /// The notice time, 20:30 by default.
    public static var clock: (hour: Int, minute: Int) {
        let hour = AppDefaults.store.object(forKey: hourKey) as? Int ?? 20
        let minute = AppDefaults.store.object(forKey: minuteKey) as? Int ?? 30
        return (min(max(hour, 0), 23), min(max(minute, 0), 59))
    }

    /// Whether Home offers the wrap-up at a time: from 18:00 or from the notice time, whichever is earlier.
    public static func isEvening(_ now: Date, calendar: Calendar = .current) -> Bool {
        let parts = calendar.dateComponents([.hour, .minute], from: now)
        let minutes = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        let start = isEnabled ? min(homeHour * 60, clock.hour * 60 + clock.minute) : homeHour * 60
        return minutes >= start
    }

    /// Schedules or removes the daily notice after a change of the settings.
    public static func reschedule() async {
        LififyNotifications.cancelDaily(id: noticeID)
        guard isEnabled, await LififyNotifications.requestAccess() else { return }
        LififyNotifications.scheduleDaily(
            id: noticeID,
            title: L("Feierabend für heute? 🌙", "Calling it a day? 🌙"),
            body: L("Zwei Minuten: Haken setzen, Zuordnungen prüfen, Mahlzeiten nachtragen, Tag bewerten. Dann ab aufs Sofa.",
                    "Two minutes: check off, confirm assignments, add meals, rate the day. Then off to the couch."),
            hour: clock.hour, minute: clock.minute, route: route
        )
    }
}
