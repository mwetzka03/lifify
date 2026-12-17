import Foundation
import LififyCore
import LififyFinance
import Testing

extension LififyRuleTests {
    /// The "as of" line under the depot's net worth, and the cached quote times it is built from.
    @Suite("Price time line")
    @MainActor
    struct PriceTimeLineTests {
        /// A time on 16 December 2026 or the given day, in the app's calendar.
        private func at(_ day: Int, _ hour: Int, _ minute: Int, second: Int = 0) -> Date {
            var parts = DateComponents()
            parts.year = 2026
            parts.month = 12
            parts.day = day
            parts.hour = hour
            parts.minute = minute
            parts.second = second
            return AppDate.calendar.date(from: parts) ?? .distantPast
        }

        @Test func positionKeepsProviderQuoteTime() {
            let quote = at(16, 17, 35)
            let fetched = at(16, 22, 41)
            #expect(MarketDataService.priceTime(quote: quote, fetchedAt: fetched) == quote)
        }

        @Test func positionFallsBackToFetchTimeWithoutQuoteTime() {
            let fetched = at(16, 22, 41)
            #expect(MarketDataService.priceTime(quote: nil, fetchedAt: fetched) == fetched)
        }

        @Test func noKnownTimeGivesNoLine() {
            #expect(PriceTimeLine.text(oldest: nil, newest: nil) == nil)
        }

        @Test func oneKnownTimeIsShownAlone() {
            let time = at(16, 17, 35)
            let line = PriceTimeLine.text(oldest: time, newest: nil)
            #expect(line == PriceTimeLine.text(oldest: nil, newest: time))
            #expect(line?.contains(AppDate.numericWithTime(time)) == true)
            #expect(line?.contains(AppDate.time(time)) == true)
        }

        @Test func sameMinuteShowsOneTimeOnly() {
            let oldest = at(16, 17, 35, second: 5)
            let newest = at(16, 17, 35, second: 50)
            #expect(PriceTimeLine.text(oldest: oldest, newest: newest) == PriceTimeLine.text(oldest: oldest, newest: nil))
        }

        @Test func sameDayShowsOneDateWithTwoTimes() {
            let oldest = at(16, 17, 35)
            let newest = at(16, 22, 41)
            let line = PriceTimeLine.text(oldest: oldest, newest: newest) ?? ""
            #expect(line.contains(AppDate.numericWithTime(oldest)))
            #expect(line.contains(AppDate.time(newest)))
            #expect(!line.contains(" – "))
        }

        @Test func differentDaysShowBothFullDates() {
            let oldest = at(15, 17, 35)
            let newest = at(16, 22, 41)
            let line = PriceTimeLine.text(oldest: oldest, newest: newest) ?? ""
            #expect(line.contains(AppDate.numericWithTime(oldest)))
            #expect(line.contains(AppDate.numericWithTime(newest)))
            #expect(line.contains(" – "))
        }

        @Test func reversedArgumentsGiveTheSameLine() {
            let oldest = at(15, 17, 35)
            let newest = at(16, 22, 41)
            #expect(PriceTimeLine.text(oldest: newest, newest: oldest) == PriceTimeLine.text(oldest: oldest, newest: newest))
        }

        @Test func freshCacheHasNoQuoteTimes() async throws {
            try await withTestStore { _ in
                #expect(MarketDataService.oldestQuoteTime == nil)
                #expect(MarketDataService.lastQuoteTime == nil)
                #expect(MarketDataService.asOfLine == nil)
            }
        }

        @Test func refreshKeepsOldestAndNewestTime() async throws {
            try await withTestStore { _ in
                let etf = at(16, 17, 35)
                let usStock = at(16, 22, 41)
                MarketDataService.recordQuoteTimes([usStock, etf, at(16, 18, 0)])
                #expect(MarketDataService.oldestQuoteTime == etf)
                #expect(MarketDataService.lastQuoteTime == usStock)
                #expect(MarketDataService.asOfLine == PriceTimeLine.text(oldest: etf, newest: usStock))
            }
        }

        @Test func refreshWithoutTimesKeepsThePreviousOnes() async throws {
            try await withTestStore { _ in
                let etf = at(16, 17, 35)
                MarketDataService.recordQuoteTimes([etf])
                MarketDataService.recordQuoteTimes([])
                #expect(MarketDataService.oldestQuoteTime == etf)
                #expect(MarketDataService.lastQuoteTime == etf)
            }
        }
    }
}
