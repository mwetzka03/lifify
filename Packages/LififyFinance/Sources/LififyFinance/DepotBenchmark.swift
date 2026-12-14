import Foundation
import LififyCore

/// One position as the return history sees it: its trades and its daily prices.
public struct BenchmarkPosition: Sendable {
    /// One trade: the shares it adds (negative for a sale) and the money that went in (negative out).
    public struct Trade: Sendable {
        public let dayKey: String
        public let quantity: Double
        public let cashCents: Int
        public let unitPriceCents: Int

        /// Creates a trade.
        public init(dayKey: String, quantity: Double, cashCents: Int, unitPriceCents: Int) {
            self.dayKey = dayKey
            self.quantity = quantity
            self.cashCents = cashCents
            self.unitPriceCents = unitPriceCents
        }
    }

    public let trades: [Trade]
    /// Closing prices in cents by day key.
    public let prices: [String: Int]

    /// Creates a position; trades and prices are sorted inside.
    public init(trades: [Trade], prices: [String: Int]) {
        self.trades = trades.sorted { $0.dayKey < $1.dayKey }
        self.prices = prices
    }
}

/// One day of the comparison: both returns since the start, as factors (1.05 = +5 %).
public struct BenchmarkPoint: Equatable, Identifiable, Sendable {
    public let dayKey: String
    public let depot: Double
    public let index: Double

    public var id: String { dayKey }
}

/// The periods the comparison offers.
public enum BenchmarkPeriod: String, CaseIterable, Identifiable, Sendable {
    case month, yearToDate, year, threeYears, fiveYears

    public var id: String { rawValue }

    /// The first day of the period.
    public func start(now: Date, calendar: Calendar = .current) -> Date {
        let today = calendar.startOfDay(for: now)
        switch self {
        case .month: return calendar.date(byAdding: .month, value: -1, to: today) ?? today
        case .yearToDate: return calendar.date(from: calendar.dateComponents([.year], from: today)) ?? today
        case .year: return calendar.date(byAdding: .year, value: -1, to: today) ?? today
        case .threeYears: return calendar.date(byAdding: .year, value: -3, to: today) ?? today
        case .fiveYears: return calendar.date(byAdding: .year, value: -5, to: today) ?? today
        }
    }
}

/// The depot's time-weighted return against an index.
///
/// Time-weighted means money paid in or taken out does not count as gain: each day's return is
/// (value − value of the shares moved in that day) ÷ yesterday's value, and the days are chained. That makes the
/// depot comparable with an index, which has no deposits.
public enum DepotBenchmark {
    /// The Yahoo Finance symbol that stands for the MSCI World: iShares Core MSCI World on Xetra,
    /// in euros and with dividends reinvested, so it compares like an accumulating depot.
    public static let indexSymbol = "EUNL.DE"

    /// Chains both returns over the index's trading days of a period.
    ///
    /// - Parameters:
    ///   - positions: The depot's positions with trades and prices.
    ///   - index: The index closes in cents by day key.
    ///   - startKey: The first day of the period.
    /// - Returns: One point per index day from the first day the depot has value; empty without overlap.
    public static func compare(positions: [BenchmarkPosition], index: [String: Int], startKey: String) -> [BenchmarkPoint] {
        let days = index.keys.filter { $0 >= startKey }.sorted()
        var walkers = positions.map(PositionWalker.init)
        var points: [BenchmarkPoint] = []
        var previousValue = 0.0
        var depot = 1.0
        var indexStart: Int?
        for day in days {
            var value = 0.0
            var flow = 0.0
            for i in walkers.indices {
                let step = walkers[i].advance(to: day)
                value += step.value
                flow += step.flow
            }
            guard value > 0 else { previousValue = 0; continue }
            if previousValue > 0 {
                depot *= (value - flow) / previousValue
            }
            previousValue = value
            let close = index[day] ?? 0
            if indexStart == nil { indexStart = close }
            guard let base = indexStart, base > 0 else { continue }
            points.append(BenchmarkPoint(dayKey: day, depot: depot, index: Double(close) / Double(base)))
        }
        return points
    }

    /// The trades of a position from its lots: buys add shares and money, sales take both out.
    public static func trades(of lots: [HoldingLot]) -> [BenchmarkPosition.Trade] {
        lots.map { lot in
            let sign = lot.isSale ? -1.0 : 1.0
            return BenchmarkPosition.Trade(
                dayKey: lot.date.dayKey, quantity: sign * lot.quantity,
                cashCents: Int(sign) * abs(lot.amountCents), unitPriceCents: lot.unitPriceCents
            )
        }
    }
}

/// Walks one position through the days: shares held, last known price, and money moved.
private struct PositionWalker {
    let position: BenchmarkPosition
    let priceKeys: [String]
    var tradeIndex = 0
    var priceIndex = 0
    var quantity = 0.0
    var price = 0.0

    init(_ position: BenchmarkPosition) {
        self.position = position
        priceKeys = position.prices.keys.sorted()
    }

    /// Moves to a day and returns the position's value and the value that went in since the last day.
    ///
    /// The shares bought or sold count at that day's close, not at the money paid: a gift, a
    /// cashback share, or a trade above the close otherwise showed up as gain or loss, and on a
    /// small early depot one such day made the return jump by a third.
    mutating func advance(to day: String) -> (value: Double, flow: Double) {
        var moved = 0.0
        var cash = 0.0
        while tradeIndex < position.trades.count, position.trades[tradeIndex].dayKey <= day {
            let trade = position.trades[tradeIndex]
            moved += trade.quantity
            cash += Double(trade.cashCents)
            // Without a close yet, the trade's own price values the position.
            if price == 0 { price = Double(trade.unitPriceCents) }
            tradeIndex += 1
        }
        while priceIndex < priceKeys.count, priceKeys[priceIndex] <= day {
            price = Double(position.prices[priceKeys[priceIndex]] ?? 0)
            priceIndex += 1
        }
        quantity += moved
        let flow = price > 0 ? moved * price : cash
        return (max(quantity, 0) * price, flow)
    }
}

extension DepotBenchmark {
    /// The depot's positions with their lots and stored daily closes.
    @MainActor
    public static func positions(holdings: [PortfolioHolding]) -> [BenchmarkPosition] {
        let lots = HoldingLotStore.allByHolding()
        return holdings.compactMap { holding in
            guard let held = lots[holding.id], !held.isEmpty else { return nil }
            return BenchmarkPosition(trades: trades(of: held), prices: HistoricalPriceStore.allCents(for: holding.id))
        }
    }
}
