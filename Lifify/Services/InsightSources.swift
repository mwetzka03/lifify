import Foundation
import LififyCore
import LififyFinance
import LififyHealth
import SwiftData

/// Gathers the past days for the insights from finance, training, steps, meals, and the day ratings.
@MainActor
enum InsightSources {
    /// The finished days of the insight window, oldest first; today is left out because it is not over.
    ///
    /// - Parameters:
    ///   - context: The database context.
    ///   - sessions: The training sessions.
    ///   - steps: Daily steps from Apple Health; empty when it is off.
    ///   - now: The current time.
    /// - Returns: One day per calendar day of the window.
    static func days(context: ModelContext, sessions: [WorkoutSession], steps: [HealthDayValue], now: Date = AppClock.now) -> [InsightDay] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let keys = (1...Insights.windowDays).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today)?.dayKey }
        let trained = Set(sessions.map(\.startedAt.dayKey))
        let spending = spendingByDay(context: context)
        let stepsByDay = Dictionary(steps.map { ($0.date.dayKey, Int($0.value.rounded())) }, uniquingKeysWith: max)
        let fastFood = Set(MealLog.all().filter { $0.kind == .fastFood }.map(\.dayKey))
        let ratings = DayRatingStore.all()
        return keys.map { key in
            InsightDay(
                dayKey: key,
                trained: trained.contains(key),
                spentCents: spending.covers(key) ? spending.totals[key, default: 0] : nil,
                steps: stepsByDay[key],
                fastFood: fastFood.contains(key),
                mood: ratings[key]?.mood,
                energy: ratings[key]?.energy
            )
        }
    }

    /// Counted expenses per day, and from which day on bookings exist, so earlier days are unknown
    /// rather than zero.
    private static func spendingByDay(context: ModelContext) -> (totals: [String: Int], covers: (String) -> Bool) {
        let entries = (try? context.fetch(FetchDescriptor<LedgerEntry>())) ?? []
        var totals: [String: Int] = [:]
        for entry in entries where entry.kind == .expense {
            totals[entry.date.dayKey, default: 0] += RefundLinkStore.countedExpenseCents(of: entry, entries: entries)
        }
        let first = entries.map(\.date).min()?.dayKey
        return (totals, { key in first.map { key >= $0 } ?? false })
    }
}
