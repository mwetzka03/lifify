import Foundation
import LififyCore

/// One fund with its value and cost ratio.
public struct FundCostLine: Identifiable, Equatable, Sendable {
    /// The ISIN, which joins positions of the same fund across accounts.
    public let id: String
    public let name: String
    public let valueCents: Int
    /// The yearly cost ratio in percent, such as 0.2, or `nil` while unknown.
    public let percent: Double?

    /// Creates a line.
    public init(id: String, name: String, valueCents: Int, percent: Double?) {
        self.id = id
        self.name = name
        self.valueCents = valueCents
        self.percent = percent
    }

    /// What the fund costs per year at today's value, or `nil` while the ratio is unknown.
    public var yearlyCents: Int? {
        percent.map { Int((Double(valueCents) * $0 / 100).rounded()) }
    }
}

/// The weighted cost ratio of the depot's funds.
public struct FundCostSummary: Equatable, Sendable {
    public var lines: [FundCostLine] = []
    /// The value-weighted ratio of the funds with a known ratio, or `nil` without any.
    public var weightedPercent: Double?
    /// The yearly cost of the funds with a known ratio.
    public var yearlyCents = 0
    /// Funds without a ratio; they are left out of both figures.
    public var missing: [String] = []
}

/// The cost ratio (TER) of funds, entered by hand per ISIN, and what the depot pays for it.
///
/// The ratio is the yearly cost in percent of the fund's value. The weighted ratio is
/// Σ value × ratio ÷ Σ value over the funds with a known ratio.
@MainActor
public enum FundCosts {
    /// The stored ratio of a fund in percent.
    public static func percent(isin: String) -> Double? {
        LinkTable.map(.fundCostRatio)[isin.uppercased()].flatMap(Double.init)
    }

    /// Stores a ratio; `nil` or a value outside 0…10 % removes it.
    public static func setPercent(_ percent: Double?, isin: String) {
        let value = percent.flatMap { (0...10).contains($0) ? String($0) : nil }
        LinkTable.set(.fundCostRatio, key: isin.uppercased(), value: value)
    }

    /// The funds of the depot with their value and ratio, largest first.
    ///
    /// - Parameters:
    ///   - holdings: All positions; only funds count.
    ///   - now: The day of the values.
    /// - Returns: One line per fund ISIN with the weighted ratio and yearly cost.
    public static func summary(holdings: [PortfolioHolding], now: Date = FinanceClock.now) -> FundCostSummary {
        var values: [String: (name: String, cents: Int)] = [:]
        for holding in holdings where FundDetection.isFund(holding) {
            let key = holding.symbol.isEmpty ? holding.id.uuidString : holding.symbol.uppercased()
            let cents = HoldingMaintenance.marketValue(of: holding, through: now, holdings: holdings)
            guard cents > 0 else { continue }
            values[key, default: (holding.name, 0)].cents += cents
        }
        let lines = values
            .map { FundCostLine(id: $0.key, name: $0.value.name, valueCents: $0.value.cents, percent: percent(isin: $0.key)) }
            .sorted { $0.valueCents > $1.valueCents }
        return summary(lines)
    }

    /// The weighted ratio and yearly cost of given lines.
    public nonisolated static func summary(_ lines: [FundCostLine]) -> FundCostSummary {
        let known = lines.filter { $0.percent != nil }
        let value = known.reduce(0) { $0 + $1.valueCents }
        let weighted = known.reduce(0.0) { $0 + Double($1.valueCents) * ($1.percent ?? 0) }
        return FundCostSummary(
            lines: lines,
            weightedPercent: value > 0 ? weighted / Double(value) : nil,
            yearlyCents: known.reduce(0) { $0 + ($1.yearlyCents ?? 0) },
            missing: lines.filter { $0.percent == nil }.map(\.name)
        )
    }
}

/// Tells funds from single stocks, the same way everywhere in the depot.
@MainActor
public enum FundDetection {
    /// A fund is known by its data source, stored holdings, market type, or name.
    public static func isFund(_ holding: PortfolioHolding) -> Bool {
        let name = holding.name.uppercased()
        return FundSource.resolve(isin: holding.symbol, name: holding.name) != nil
            || FundCompositionStore.composition(isin: holding.symbol, name: holding.name) != nil
            || ReturnScenario.isETF(holding)
            || name.contains("ETF") || name.contains("UCITS")
    }
}
