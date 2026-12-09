import Foundation
import LififyCore

/// The terms of a knock-out product as Trade Republic lists them: direction, strike, ratio, and
/// the underlying. They let the app value the product from its underlying's price, since Yahoo
/// Finance has no quotes for these certificates.
public struct DerivativeTerms: Codable, Equatable, Sendable {
    /// Whether the product gains when the underlying rises or falls.
    public enum Direction: String, Codable, Sendable {
        case long
        case short
    }

    public var direction: Direction
    /// The strike in the underlying's unit, such as index points or dollars.
    public var strike: Double
    /// How much of the underlying one piece stands for, such as 0.01.
    public var ratio: Double
    /// The currency the underlying is quoted in, such as "USD"; "PKT" alone means points.
    public var underlyingCurrency: String
    public var underlyingISIN: String
    public var underlyingName: String

    public init(direction: Direction, strike: Double, ratio: Double, underlyingCurrency: String, underlyingISIN: String, underlyingName: String) {
        self.direction = direction
        self.strike = strike
        self.ratio = ratio
        self.underlyingCurrency = underlyingCurrency
        self.underlyingISIN = underlyingISIN
        self.underlyingName = underlyingName
    }

    /// The inner value of one piece in the underlying's currency: the distance to the strike
    /// times the ratio, never below zero. It leaves out the issuer's small financing premium.
    public func value(underlying price: Double) -> Double {
        let distance = direction == .long ? price - strike : strike - price
        return max(distance, 0) * ratio
    }

    /// Reads the terms of a knock-out from a portfolio row's `derivativeInfo`. Factor
    /// certificates and other products return `nil`: their value depends on the path, not only
    /// on today's price.
    ///
    /// - Parameters:
    ///   - info: The `derivativeInfo` object of a portfolio position.
    ///   - name: The position's name, such as "Long 25.408,5729 Pt.", used when the direction is missing.
    /// - Returns: The terms, or `nil` when the product cannot be valued this way.
    public static func read(_ info: [String: Any], name: String) -> DerivativeTerms? {
        guard (info["productGroupType"] as? String)?.lowercased() == "knockoutproduct",
              info["knocked"] as? Bool != true,
              let properties = info["properties"] as? [String: Any],
              let strike = number(properties["strike"]), strike > 0,
              let ratio = number(properties["size"]), ratio > 0,
              let underlying = info["underlying"] as? [String: Any]
        else { return nil }
        let option = ((properties["optionType"] as? String) ?? name).lowercased()
        let direction: Direction = option.hasPrefix("short") ? .short : .long
        let currency = (properties["underlyingCurrency"] as? String) ?? (properties["currency"] as? String) ?? "EUR"
        return DerivativeTerms(
            direction: direction,
            strike: strike,
            ratio: ratio,
            underlyingCurrency: currency.uppercased(),
            underlyingISIN: ((underlying["isin"] as? String) ?? "").uppercased(),
            underlyingName: (underlying["shortName"] as? String) ?? (underlying["name"] as? String) ?? ""
        )
    }

    /// The Yahoo Finance symbol of an index underlying, which the ISIN search does not find.
    public var indexSymbol: String? {
        Self.indexSymbols[underlyingISIN]
    }

    /// Index ISINs and their Yahoo symbols for the indices knock-outs are most often written on.
    static let indexSymbols: [String: String] = [
        "US6311011026": "^NDX",
        "US78378X1072": "^GSPC",
        "US2605661048": "^DJI",
        "DE0008469008": "^GDAXI",
        "EU0009658145": "^STOXX50E",
        "GB0001383545": "^FTSE",
        "JP9010C00002": "^N225"
    ]

    private static func number(_ value: Any?) -> Double? {
        if let value = value as? Double { return value }
        if let value = value as? NSNumber { return value.doubleValue }
        if let value = value as? String { return Double(value) }
        return nil
    }
}

/// The stored terms of the knock-outs in the depot, by the product's ISIN.
@MainActor
public enum DerivativeTermsStore {
    /// The terms of a product, if it is a knock-out the app can value.
    public static func terms(for isin: String) -> DerivativeTerms? {
        guard let raw = LinkTable.map(.derivativeTerms)[isin.uppercased()], let data = raw.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(DerivativeTerms.self, from: data)
    }

    /// Stores the terms of every knock-out in the live depot and drops those no longer held.
    public static func replace(with positions: [TradeRepublicPosition]) {
        var values: [String: String] = [:]
        for position in positions {
            guard let terms = position.derivative,
                  let data = try? JSONEncoder().encode(terms),
                  let text = String(data: data, encoding: .utf8)
            else { continue }
            values[position.isin.uppercased()] = text
        }
        LinkTable.replace(.derivativeTerms, with: values)
    }
}
