import Foundation
import LififyCore
import LififyFinance
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The depot's time-weighted return against the index.
    @Suite("Depot benchmark")
    struct DepotBenchmarkTests {
        private typealias Trade = BenchmarkPosition.Trade

        @Test func moneyPaidInIsNotCountedAsGain() {
            // Price 100 → 110 → 121, with a second buy of the same size on day two.
            let position = BenchmarkPosition(
                trades: [Trade(dayKey: "2026-01-01", quantity: 10, cashCents: 1_000, unitPriceCents: 100),
                         Trade(dayKey: "2026-01-02", quantity: 10, cashCents: 1_100, unitPriceCents: 110)],
                prices: ["2026-01-01": 100, "2026-01-02": 110, "2026-01-03": 121]
            )
            let index = ["2026-01-01": 1_000, "2026-01-02": 1_050, "2026-01-03": 1_100]
            let points = DepotBenchmark.compare(positions: [position], index: index, startKey: "2026-01-01")
            #expect(points.count == 3)
            #expect(abs(points[1].depot - 1.10) < 0.000_001)
            #expect(abs(points[2].depot - 1.21) < 0.000_001)
            #expect(abs(points[2].index - 1.10) < 0.000_001)
        }

        @Test func aSaleTakesMoneyOutWithoutALoss() {
            let position = BenchmarkPosition(
                trades: [Trade(dayKey: "2026-01-01", quantity: 10, cashCents: 1_000, unitPriceCents: 100),
                         Trade(dayKey: "2026-01-02", quantity: -5, cashCents: -500, unitPriceCents: 100)],
                prices: ["2026-01-01": 100, "2026-01-02": 100]
            )
            let points = DepotBenchmark.compare(positions: [position], index: ["2026-01-01": 1, "2026-01-02": 1], startKey: "2026-01-01")
            #expect(abs((points.last?.depot ?? 0) - 1) < 0.000_001)
        }

        @Test func thePeriodStartsWhereTheDepotFirstHasValue() {
            let position = BenchmarkPosition(
                trades: [Trade(dayKey: "2026-01-03", quantity: 1, cashCents: 100, unitPriceCents: 100)],
                prices: [:]
            )
            let index = ["2026-01-01": 1_000, "2026-01-02": 1_000, "2026-01-03": 2_000, "2026-01-04": 2_200]
            let points = DepotBenchmark.compare(positions: [position], index: index, startKey: "2026-01-02")
            #expect(points.map(\.dayKey) == ["2026-01-03", "2026-01-04"])
            #expect(abs(points[1].index - 1.1) < 0.000_001)
            // Without a close, the trade's own price values the position.
            #expect(points[1].depot == 1)
        }

        @Test func aGiftedShareIsNotCountedAsGain() {
            // A free share on day two: no money paid, but it must not lift the return.
            let position = BenchmarkPosition(
                trades: [Trade(dayKey: "2026-01-01", quantity: 1, cashCents: 100, unitPriceCents: 100),
                         Trade(dayKey: "2026-01-02", quantity: 1, cashCents: 0, unitPriceCents: 0)],
                prices: ["2026-01-01": 100, "2026-01-02": 100]
            )
            let points = DepotBenchmark.compare(positions: [position], index: ["2026-01-01": 1, "2026-01-02": 1], startKey: "2026-01-01")
            #expect(abs((points.last?.depot ?? 0) - 1) < 0.000_001)
        }

        /// Daily candles at 09:00 Berlin time on 14, 15, and 16 Dec 2026, with the given closes.
        private func berlinCandles(_ prices: [Double]) -> [(date: Date, price: Double)] {
            let start = Date(timeIntervalSince1970: 1_797_235_200) // 14 Dec 2026, 09:00 Berlin
            return prices.enumerated().map { (start.addingTimeInterval(Double($0.offset) * 86_400), $0.element) }
        }

        private let berlin = TimeZone(identifier: "Europe/Berlin")

        @Test func todayIsMeasuredAgainstThePreviousDayNotTheRangeStart() {
            let elevenOnTheSixteenth = Date(timeIntervalSince1970: 1_797_235_200 + 2 * 86_400 + 2 * 3_600)
            let candles = berlinCandles([50, 98, 100])
            #expect(MarketDataService.previousClose(reported: nil, closes: candles, timeZone: berlin, now: elevenOnTheSixteenth) == 98)
            #expect(MarketDataService.previousClose(reported: 99, closes: candles, timeZone: berlin, now: elevenOnTheSixteenth) == 99)
            // The close before a five-year range is never taken for yesterday's close.
            #expect(MarketDataService.previousClose(reported: nil, chartPrevious: 10, closes: candles, timeZone: berlin, now: elevenOnTheSixteenth) == 98)
            #expect(MarketDataService.previousClose(reported: nil, closes: [], timeZone: berlin, now: elevenOnTheSixteenth) == nil)
        }

        @Test func beforeTheFirstTradeOfTheDayTodayDoesNotCompareWithTheDayBeforeYesterday() {
            // The latest candle is from the 15th; on the morning of the 16th nothing traded yet.
            let candles = berlinCandles([50, 98])
            let sixteenthEarly = Date(timeIntervalSince1970: 1_797_235_200 + 86_400 + 22 * 3_600) // 16 Dec, 07:00 Berlin
            #expect(MarketDataService.previousClose(reported: nil, closes: candles, timeZone: berlin, now: sixteenthEarly) == 98)
            // Without the exchange's time zone the day is not compared.
            #expect(MarketDataService.previousClose(reported: nil, closes: candles, timeZone: nil, now: sixteenthEarly) == 50)
        }

        @Test func aRangeWithOnlyTodaysCandleUsesTheCloseBeforeTheRange() {
            let today = berlinCandles([100])
            let later = today[0].date.addingTimeInterval(3_600)
            #expect(MarketDataService.previousClose(reported: nil, chartPrevious: 97, closes: today, timeZone: berlin, now: later) == 97)
            #expect(MarketDataService.previousClose(reported: nil, closes: today, timeZone: berlin, now: later) == nil)
        }

        @Test func pricesAreLoadedAgainAfterFifteenMinutes() {
            let now = Date(timeIntervalSince1970: 1_797_242_400)
            #expect(MarketDataService.isStale(lastRefresh: nil, now: now))
            #expect(!MarketDataService.isStale(lastRefresh: now.addingTimeInterval(-14 * 60), now: now))
            #expect(MarketDataService.isStale(lastRefresh: now.addingTimeInterval(-15 * 60), now: now))
            #expect(MarketDataService.isStale(lastRefresh: now.addingTimeInterval(-12 * 3_600), now: now))
            // A clock set back must not keep prices from loading.
            #expect(MarketDataService.isStale(lastRefresh: now.addingTimeInterval(3_600), now: now))
        }

        @Test func lotsBecomeTradesAndDayKeysParseBack() {
            let buy = HoldingLot(date: Date(dayKey: "2026-03-05")!, quantity: 2, unitPriceCents: 500, amountCents: 1_000, isSale: false, isSavingsPlan: true)
            let sale = HoldingLot(date: Date(dayKey: "2026-03-06")!, quantity: 1, unitPriceCents: 600, amountCents: 600, isSale: true, isSavingsPlan: false)
            let trades = DepotBenchmark.trades(of: [buy, sale])
            #expect(trades.map(\.quantity) == [2, -1])
            #expect(trades.map(\.cashCents) == [1_000, -600])
            #expect(trades.map(\.dayKey) == ["2026-03-05", "2026-03-06"])
            #expect(Date(dayKey: "kein Tag") == nil)
        }
    }
}
