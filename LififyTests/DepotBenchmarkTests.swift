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

        @Test func todayIsMeasuredAgainstThePreviousDayNotTheRangeStart() {
            #expect(MarketDataService.previousClose(reported: nil, closes: [50, 98, 100]) == 98)
            #expect(MarketDataService.previousClose(reported: 99, closes: [50, 98, 100]) == 99)
            #expect(MarketDataService.previousClose(reported: nil, closes: [100]) == nil)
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
