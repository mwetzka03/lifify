import Foundation
import LififyCore

/// What kind of security a depot position is, so the list can show it with its own symbol.
public enum SecurityKind: String, CaseIterable, Sendable {
    case fund, stock, derivative, crypto

    /// The SF Symbol of the kind.
    public var symbol: String {
        switch self {
        case .fund: "chart.pie.fill"
        case .stock: "building.columns.fill"
        case .derivative: "bolt.fill"
        case .crypto: "bitcoinsign"
        }
    }

    /// The short name, such as "ETF".
    public var label: String {
        switch self {
        case .fund: "ETF"
        case .stock: Strings.Finance.stock
        case .derivative: Strings.Finance.derivative
        case .crypto: "Krypto"
        }
    }

    /// Classifies a position: crypto by its pseudo ISIN, knock-outs by their terms or title, funds
    /// by the fund rules or a share class in the name such as "(Acc)", everything else as a stock.
    @MainActor
    public static func of(_ holding: PortfolioHolding) -> SecurityKind {
        if MarketDataService.cryptoTicker(from: holding.symbol.uppercased()) != nil { return .crypto }
        if DerivativeTermsStore.terms(for: holding.symbol) != nil || TradeRepublicTimeline.isDerivative(holding.name) {
            return .derivative
        }
        let name = holding.name.uppercased()
        if name.contains("(ACC)") || name.contains("(DIST)") || FundDetection.isFund(holding) { return .fund }
        return .stock
    }
}
