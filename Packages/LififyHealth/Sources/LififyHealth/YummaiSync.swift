import Foundation
import LififyCore

/// What one sync did.
public struct YummaiSyncResult: Equatable, Sendable {
    /// True when at least one meal was added, changed, or removed.
    public var changed = false
    /// The last day that was loaded and applied, or nil when nothing was.
    public var syncedUntil: String?
    /// Why the sync stopped early, or nil when it reached today.
    public var error: YummaiError?
}

/// The two dates the sync keeps. They belong to this device and stay out of backups: after a restore
/// the start day is worked out again from the meals.
public enum YummaiState {
    public static let startKey = "lifify.yummai.startDay"
    public static let lastSyncKey = "lifify.yummai.lastSync"

    /// The first day Yummai may be loaded from, or nil before the first sync.
    public static func startDay(defaults: UserDefaults = AppDefaults.store) -> String? {
        defaults.string(forKey: startKey)
    }

    /// The last day a sync reached, or nil before the first sync.
    public static func lastSync(defaults: UserDefaults = AppDefaults.store) -> String? {
        defaults.string(forKey: lastSyncKey)
    }

    /// Forgets both dates, for example when the key is removed.
    public static func reset(defaults: UserDefaults = AppDefaults.store) {
        defaults.removeObject(forKey: startKey)
        defaults.removeObject(forKey: lastSyncKey)
    }
}

/// Loads the Yummai diary and brings the meals of Lifify in line with it.
///
/// Yummai is the main source. A meal from Yummai is read-only here; the sync replaces it, so a meal
/// deleted in Yummai disappears. Meals entered by hand and older meals are never touched.
@MainActor
public enum YummaiSync {
    /// The API takes at most 93 days per call.
    public static let blockDays = 93
    /// A sync starts this many days before the last one, to catch late edits.
    public static let overlapDays = 6

    /// Runs one sync up to today.
    ///
    /// - Parameters:
    ///   - client: Where the meals come from.
    ///   - today: The day to sync up to.
    ///   - defaults: Where the start day and the last sync are kept.
    /// - Returns: What changed and where the sync stopped. An error leaves the meals of the failed block as they were.
    public static func run(
        client: any YummaiFetching,
        today: Date = .now,
        defaults: UserDefaults = AppDefaults.store,
        calendar: Calendar = .current
    ) async -> YummaiSyncResult {
        let start = startDay(today: today, defaults: defaults, calendar: calendar)
        let first = firstDay(start: start, defaults: defaults, calendar: calendar)
        let last = NutritionPlan.dayKey(today, calendar: calendar)
        var result = YummaiSyncResult()
        for block in blocks(from: first, to: last, calendar: calendar) {
            do {
                let applied = try await load(block, client: client, calendar: calendar)
                result.changed = result.changed || applied
                result.syncedUntil = block.to
                defaults.set(block.to, forKey: YummaiState.lastSyncKey)
            } catch let error as YummaiError {
                result.error = error
                return result
            } catch {
                result.error = .network
                return result
            }
        }
        return result
    }

    /// The stored start day, or the one worked out now from the last older meal and then stored.
    static func startDay(today: Date, defaults: UserDefaults, calendar: Calendar) -> String {
        if let stored = YummaiState.startDay(defaults: defaults) { return stored }
        let day = initialStart(meals: MealLog.all(), today: today, calendar: calendar)
        defaults.set(day, forKey: YummaiState.startKey)
        return day
    }

    /// The day after the last older meal, but not after today and not more than 93 days back.
    /// Meals from Yummai do not count as older meals.
    public static func initialStart(meals: [MealRecord], today: Date, calendar: Calendar = .current) -> String {
        let todayStart = calendar.startOfDay(for: today)
        let earliest = calendar.date(byAdding: .day, value: -blockDays, to: todayStart) ?? todayStart
        let lastOld = meals.filter { $0.source != .yummai }.compactMap { NutritionPlan.date(from: $0.dayKey, calendar: calendar) }.max()
        var start = lastOld.flatMap { calendar.date(byAdding: .day, value: 1, to: $0) } ?? earliest
        start = max(min(start, todayStart), earliest)
        return NutritionPlan.dayKey(start, calendar: calendar)
    }

    /// Six days before the last sync, but never before the start day.
    static func firstDay(start: String, defaults: UserDefaults, calendar: Calendar) -> String {
        guard let synced = YummaiState.lastSync(defaults: defaults),
              let date = NutritionPlan.date(from: synced, calendar: calendar),
              let back = calendar.date(byAdding: .day, value: -overlapDays, to: date)
        else { return start }
        return max(start, NutritionPlan.dayKey(back, calendar: calendar))
    }

    /// Cuts `from`...`to` into blocks of at most 93 days that follow each other without a gap.
    public static func blocks(from: String, to: String, calendar: Calendar = .current) -> [(from: String, to: String)] {
        guard var cursor = NutritionPlan.date(from: from, calendar: calendar),
              let end = NutritionPlan.date(from: to, calendar: calendar)
        else { return [] }
        var result: [(from: String, to: String)] = []
        while cursor <= end {
            let blockEnd = min(calendar.date(byAdding: .day, value: blockDays - 1, to: cursor) ?? end, end)
            result.append((NutritionPlan.dayKey(cursor, calendar: calendar), NutritionPlan.dayKey(blockEnd, calendar: calendar)))
            guard let next = calendar.date(byAdding: .day, value: 1, to: blockEnd) else { break }
            cursor = next
        }
        return result
    }

    /// Loads one block and applies it. A truncated answer is never applied: the block is halved and loaded again.
    private static func load(_ block: (from: String, to: String), client: any YummaiFetching, calendar: Calendar) async throws -> Bool {
        let response = try await client.load(from: block.from, to: block.to)
        guard response.truncated else {
            return replace(response.entries, from: block.from, to: block.to, calendar: calendar)
        }
        guard block.from < block.to, let halves = halves(of: block, calendar: calendar) else { throw YummaiError.truncated }
        let firstChanged = try await load(halves.0, client: client, calendar: calendar)
        let secondChanged = try await load(halves.1, client: client, calendar: calendar)
        return firstChanged || secondChanged
    }

    /// Splits a block into two that follow each other.
    private static func halves(
        of block: (from: String, to: String),
        calendar: Calendar
    ) -> ((from: String, to: String), (from: String, to: String))? {
        guard let start = NutritionPlan.date(from: block.from, calendar: calendar),
              let end = NutritionPlan.date(from: block.to, calendar: calendar),
              let days = calendar.dateComponents([.day], from: start, to: end).day,
              let middle = calendar.date(byAdding: .day, value: days / 2, to: start),
              let next = calendar.date(byAdding: .day, value: 1, to: middle)
        else { return nil }
        return (
            (block.from, NutritionPlan.dayKey(middle, calendar: calendar)),
            (NutritionPlan.dayKey(next, calendar: calendar), block.to)
        )
    }

    /// Replaces the Yummai meals of `from`...`to` by `entries`. Meals of other sources stay as they are.
    ///
    /// - Returns: True when a meal was added, changed, or removed.
    static func replace(_ entries: [YummaiEntry], from: String, to: String, calendar: Calendar) -> Bool {
        let inRange = entries.filter { $0.date >= from && $0.date <= to }
        let fresh = Dictionary(inRange.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        var changed = removeStale(keeping: Set(fresh.keys), from: from, to: to)
        let known = Dictionary(
            MealLog.all().compactMap { meal in meal.yummaiID.map { ($0, meal) } },
            uniquingKeysWith: { first, _ in first }
        )
        for entry in fresh.values {
            let record = YummaiMapping.meal(from: entry, existing: known[entry.id], calendar: calendar)
            guard record != known[entry.id] else { continue }
            MealLog.upsert(record)
            changed = true
        }
        return changed
    }

    /// Removes Yummai meals of the period that Yummai no longer lists, and copies of the same Yummai id.
    private static func removeStale(keeping ids: Set<String>, from: String, to: String) -> Bool {
        var seen = Set<String>()
        var removed = false
        for meal in MealLog.all() where meal.source == .yummai && meal.dayKey >= from && meal.dayKey <= to {
            let id = meal.yummaiID ?? ""
            if ids.contains(id), seen.insert(id).inserted { continue }
            MealLog.remove(id: meal.id)
            removed = true
        }
        return removed
    }
}
