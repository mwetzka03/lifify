import Foundation
import LififyCore

/// One buy or sale of a derivative product, read from its booking.
public struct DerivativeTrade: Equatable {
    /// The booking the trade comes from.
    public var entryID: UUID
    public var date: Date
    /// The pairing key: the folded product title without a "Kauf:" or "Verkauf:" prefix.
    public var product: String
    /// The product title as booked, without the prefix.
    public var title: String
    public var isSale: Bool
    /// The cash of the trade in whole cents, always positive.
    public var amountCents: Int
    /// The number of units, when the booking names it.
    public var quantity: Double?

    public init(entryID: UUID, date: Date, product: String, title: String, isSale: Bool, amountCents: Int, quantity: Double?) {
        self.entryID = entryID
        self.date = date
        self.product = product
        self.title = title
        self.isSale = isSale
        self.amountCents = amountCents
        self.quantity = quantity
    }
}

/// A derivative product whose open position was sold completely.
public struct ClosedDerivative: Identifiable, Equatable {
    public var id: String { "\(product)|\(closedOn.timeIntervalSince1970)" }
    public var product: String
    public var title: String
    /// The day of the sale that closed the position.
    public var closedOn: Date
    /// The average cost of everything sold in this round.
    public var costCents: Int
    public var proceedsCents: Int
    public var differenceCents: Int
}

/// Pairs buys and sales of derivatives such as knock-outs by their product title.
///
/// Knock-outs reuse the underlying's ISIN and have no lots, so their bookings are paired by
/// title ("Long 126,39 $"). A sale removes the average cost: by units when every buy of the open
/// position and the sale name their units, otherwise the sale closes the whole open position.
@MainActor
public enum DerivativeTrades {
    /// Title prefixes of notice bookings, in both languages.
    nonisolated private static let buyPrefixes = ["Kauf:", "Buy:", "Purchase:"]
    nonisolated private static let salePrefixes = ["Verkauf:", "Sale:", "Sell:"]

    /// Reads a derivative trade from a booking, or nil for any other booking.
    public static func trade(of entry: LedgerEntry) -> DerivativeTrade? {
        let (title, prefixSale) = strippedTitle(entry.title)
        guard TradeRepublicTimeline.isDerivative(title) else { return nil }
        guard let isSale = direction(of: entry, prefixSale: prefixSale) else { return nil }
        let amount = abs(entry.amountCents)
        guard amount > 0 else { return nil }
        return DerivativeTrade(
            entryID: entry.id,
            date: entry.date,
            product: productKey(title),
            title: title,
            isSale: isSale,
            amountCents: amount,
            quantity: quantity(in: entry.notes)
        )
    }

    /// The realized result of a derivative sale booking, or nil when it is none or has no known buy.
    ///
    /// - Parameters:
    ///   - entry: The sale booking.
    ///   - entries: All bookings, to find the buys and earlier sales of the same product.
    /// - Returns: Cost, proceeds, and difference of the sale.
    public static func saleEconomics(for entry: LedgerEntry, entries: [LedgerEntry]) -> SaleEconomics? {
        guard let sale = trade(of: entry), sale.isSale else { return nil }
        let product = entries.filter { productKey(strippedTitle($0.title).title) == sale.product }
        let trades = product.compactMap(trade(of:))
        return settle(trades).sales[sale.entryID]
    }

    /// Lists the derivative products whose open position was sold completely, newest first.
    public static func closedProducts(entries: [LedgerEntry]) -> [ClosedDerivative] {
        settle(entries.compactMap(trade(of:))).closed.sorted { $0.closedOn > $1.closedOn }
    }

    /// Runs through the trades of every product in time order and settles each sale.
    ///
    /// - Parameter trades: Derivative trades of any products.
    /// - Returns: The result per sale booking and the rounds that ended with a closed position.
    nonisolated static func settle(_ trades: [DerivativeTrade]) -> (sales: [UUID: SaleEconomics], closed: [ClosedDerivative]) {
        var sales: [UUID: SaleEconomics] = [:]
        var closed: [ClosedDerivative] = []
        for group in Dictionary(grouping: trades, by: \.product).values {
            var position = DerivativePosition()
            for trade in group.sorted(by: tradeOrder) {
                guard trade.isSale else {
                    position.buy(trade)
                    continue
                }
                guard let economics = position.sell(trade) else { continue }
                sales[trade.entryID] = economics
                if let round = position.closeIfEmpty(trade) { closed.append(round) }
            }
        }
        return (sales, closed)
    }

    /// Earlier trades first; on the same moment buys before sales.
    nonisolated private static func tradeOrder(_ lhs: DerivativeTrade, _ rhs: DerivativeTrade) -> Bool {
        if lhs.date != rhs.date { return lhs.date < rhs.date }
        return !lhs.isSale && rhs.isSale
    }

    /// The pairing key of a product title: case, accents, and spacing do not matter.
    nonisolated public static func productKey(_ title: String) -> String {
        title
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    /// Removes a buy or sale prefix and says which one it was.
    nonisolated private static func strippedTitle(_ raw: String) -> (title: String, isSale: Bool?) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let prefix = buyPrefixes.first(where: { trimmed.hasPrefix($0) }) {
            return (String(trimmed.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces), false)
        }
        if let prefix = salePrefixes.first(where: { trimmed.hasPrefix($0) }) {
            return (String(trimmed.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces), true)
        }
        return (trimmed, nil)
    }

    /// Money leaving is a buy, money arriving a sale; a transfer tells by its prefix.
    private static func direction(of entry: LedgerEntry, prefixSale: Bool?) -> Bool? {
        switch entry.kind {
        case .expense: return false
        case .income: return true
        case .transfer: return prefixSale
        case .adjustment: return nil
        }
    }

    /// Reads the units from a "Stück:" or "Quantity:" line of the notes.
    nonisolated static func quantity(in notes: String) -> Double? {
        for line in notes.split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: ":", maxSplits: 1)
            guard parts.count == 2 else { continue }
            let label = parts[0].trimmingCharacters(in: .whitespaces).lowercased()
            guard label == "stück" || label == "quantity" else { continue }
            let text = parts[1].trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
            if let value = Double(text), value > 0 { return value }
        }
        return nil
    }
}

/// The open position of one derivative product while its trades are settled.
private struct DerivativePosition {
    private var costCents = 0.0
    private var quantity = 0.0
    /// False once a buy of the open position has no units; sales then close the whole position.
    private var unitsKnown = true
    private var hasBuys = false
    private var roundCost = 0.0
    private var roundProceeds = 0
    /// Set by a sale that removed the whole open position.
    private var emptied = false

    /// Adds a buy at its cash amount.
    mutating func buy(_ trade: DerivativeTrade) {
        costCents += Double(trade.amountCents)
        if let units = trade.quantity { quantity += units } else { unitsKnown = false }
        hasBuys = true
    }

    /// Removes the average cost of the sold part and returns the sale's result.
    mutating func sell(_ trade: DerivativeTrade) -> SaleEconomics? {
        guard hasBuys else { return nil }
        let share = soldShare(of: trade)
        let removed = costCents * share
        costCents -= removed
        quantity -= quantity * share
        roundCost += removed
        roundProceeds += trade.amountCents
        emptied = share >= 1
        return SaleEconomics(
            quantity: trade.quantity ?? 0,
            costCents: Int(removed.rounded()),
            proceedsCents: trade.amountCents,
            differenceCents: Int((Double(trade.amountCents) - removed).rounded())
        )
    }

    /// The part of the open position a sale removes, from 0 to 1.
    private func soldShare(of trade: DerivativeTrade) -> Double {
        guard unitsKnown, let sold = trade.quantity, quantity > 0.0000005 else { return 1 }
        let share = sold / quantity
        return share >= 1 - 0.000001 ? 1 : share
    }

    /// Ends the round when nothing is left open and returns it as a closed product.
    mutating func closeIfEmpty(_ sale: DerivativeTrade) -> ClosedDerivative? {
        guard emptied else { return nil }
        let round = ClosedDerivative(
            product: sale.product,
            title: sale.title,
            closedOn: sale.date,
            costCents: Int(roundCost.rounded()),
            proceedsCents: roundProceeds,
            differenceCents: Int((Double(roundProceeds) - roundCost).rounded())
        )
        self = DerivativePosition()
        return round
    }
}

/// The realized result shown on a sale booking, for stocks and derivatives alike.
@MainActor
public enum SaleResult {
    /// The sale's cost, proceeds, and difference: from stock lots first, else from the derivative pairing.
    public static func economics(for entry: LedgerEntry, holdings: [PortfolioHolding], entries: [LedgerEntry]) -> SaleEconomics? {
        HoldingMaintenance.saleEconomics(for: entry, holdings: holdings)
            ?? DerivativeTrades.saleEconomics(for: entry, entries: entries)
    }

    /// The difference line of a booking row: the sale result, or what remains of an expense after refunds.
    ///
    /// - Parameters:
    ///   - entry: The listed booking.
    ///   - category: Its category in the current view.
    ///   - holdings: All positions, for the stock lots.
    ///   - entries: All bookings, for refunds and derivative buys.
    /// - Returns: The difference in cents, or nil when the row shows none.
    public static func differenceCents(
        for entry: LedgerEntry,
        category: BookingCategory,
        holdings: [PortfolioHolding],
        entries: [LedgerEntry]
    ) -> Int? {
        switch category {
        case .portfolioSale:
            return economics(for: entry, holdings: holdings, entries: entries)?.differenceCents
        case .income:
            return DerivativeTrades.saleEconomics(for: entry, entries: entries)?.differenceCents
        case .expense:
            return RefundLinkStore.realExpenseCents(of: entry, entries: entries)
        default:
            return nil
        }
    }

    /// Says whether the booking is a sale that shows purchase price, sale price, and difference.
    public static func isSale(_ entry: LedgerEntry, category: BookingCategory) -> Bool {
        if category == .portfolioSale { return true }
        return category == .income && DerivativeTrades.trade(of: entry)?.isSale == true
    }
}
