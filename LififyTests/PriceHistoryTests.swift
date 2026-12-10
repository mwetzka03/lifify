import Foundation
import LififyCore
import LififyFinance
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Launch clean-up of settings: the price history cache in one file per position, moved out
    /// of UserDefaults once, the date keys stored data relies on, and retired keys.
    @Suite("Price history")
    @MainActor
    struct PriceHistoryTests {
        @Test func theOldEntryMovesOnlyForExistingPositionsAndIsDeleted() async throws {
            try await withTestStore { _ in
                let kept = UUID()
                let gone = UUID()
                let old: [String: [String: Int]] = [
                    kept.uuidString: ["2026-12-01": 10_000, "2026-12-02": 10_500],
                    gone.uuidString: ["2026-12-01": 99]
                ]
                AppDefaults.store.set(try JSONEncoder().encode(old), forKey: "lifify.historicalPrices")
                HistoricalPriceStore.moveLegacyEntry(keeping: [kept])
                #expect(AppDefaults.store.data(forKey: "lifify.historicalPrices") == nil)
                HistoricalPriceStore.clearCache()
                #expect(HistoricalPriceStore.cents(for: kept, dayKey: "2026-12-02") == 10_500)
                #expect(HistoricalPriceStore.nearestCents(for: kept, onOrBefore: "2026-12-05") == 10_500)
                #expect(HistoricalPriceStore.cents(for: gone, dayKey: "2026-12-01") == nil)
            }
        }

        @Test func dayAndMonthKeysMatchTheFormerFormatterAcrossAYear() {
            // Stored keys must not change: they index bookings, prices, and check-offs.
            let formatter = DateFormatter()
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = .autoupdatingCurrent
            var day = date(2026, 1, 1)
            for _ in 0..<(366 * 4) {
                formatter.dateFormat = "yyyy-MM-dd"
                #expect(day.dayKey == formatter.string(from: day))
                formatter.dateFormat = "yyyy-MM"
                #expect(day.monthKey == formatter.string(from: day))
                day = day.addingTimeInterval(6 * 3600 + 17)
            }
        }

        @Test func theRetiredExerciseKeyIsDeletedAtLaunch() async throws {
            try await withTestStore { _ in
                AppDefaults.store.set("old-key", forKey: "workoutAPIKey")
                AppDefaults.store.set("Mario", forKey: "userName")
                LegacyDataMigration.removeRetiredKeys()
                #expect(AppDefaults.store.string(forKey: "workoutAPIKey") == nil)
                #expect(AppDefaults.store.string(forKey: "userName") == "Mario")
            }
        }

        @Test func historiesOfDeletedPositionsAreRemoved() async throws {
            try await withTestStore { _ in
                let kept = UUID()
                let replaced = UUID()
                HistoricalPriceStore.replace(["2026-12-01": 100], holdingID: kept)
                HistoricalPriceStore.replace(["2026-12-01": 200], holdingID: replaced)
                #expect(HistoricalPriceStore.prune(keeping: [kept]) == 1)
                HistoricalPriceStore.clearCache()
                #expect(HistoricalPriceStore.cents(for: kept, dayKey: "2026-12-01") == 100)
                #expect(HistoricalPriceStore.cents(for: replaced, dayKey: "2026-12-01") == nil)
            }
        }
    }
}
