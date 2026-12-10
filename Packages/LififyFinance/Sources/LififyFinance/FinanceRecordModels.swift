import Foundation
import LififyCore
import SwiftData

/// The target share of a depot position. Was the link kind `rebalanceTarget` up to 0.6.0.
@Model
public final class StoredRebalanceTarget: LinkCompatibleRecord {
    @Attribute(.unique) public var isin: String
    /// The target share in basis points, 1 to 10,000.
    public var basisPoints: Int

    public static var linkKind: LinkKind { .rebalanceTarget }
    public var recordKey: String { isin }

    /// Stores the target of a position.
    public init(key: String, value: Int) {
        isin = key
        basisPoints = value
    }

    /// Writes a new target.
    public func update(to value: Int) {
        basisPoints = value
    }

    /// The target in basis points.
    public var value: Int { basisPoints }

    /// The basis points as text, as 0.6.0 stored them.
    public static func linkText(_ value: Int) -> String? {
        String(value)
    }

    /// Reads the basis points text of 0.6.0.
    public static func value(fromLinkText text: String, key: String) -> Int? {
        Int(text)
    }
}

/// The terms of a knock-out in the depot, by ISIN. Was the link kind `derivativeTerms`.
@Model
public final class StoredKnockOutTerms: LinkCompatibleRecord {
    @Attribute(.unique) public var isin: String
    public var directionRaw: String
    public var strike: Double
    public var ratio: Double
    public var underlyingCurrency: String
    public var underlyingISIN: String
    public var underlyingName: String

    public static var linkKind: LinkKind { .derivativeTerms }
    public var recordKey: String { isin }

    /// Stores the terms of a product.
    public init(key: String, value: DerivativeTerms) {
        isin = key
        directionRaw = value.direction.rawValue
        strike = value.strike
        ratio = value.ratio
        underlyingCurrency = value.underlyingCurrency
        underlyingISIN = value.underlyingISIN
        underlyingName = value.underlyingName
    }

    /// Writes changed terms into the row.
    public func update(to value: DerivativeTerms) {
        directionRaw = value.direction.rawValue
        strike = value.strike
        ratio = value.ratio
        underlyingCurrency = value.underlyingCurrency
        underlyingISIN = value.underlyingISIN
        underlyingName = value.underlyingName
    }

    /// The terms as the depot values them.
    public var value: DerivativeTerms {
        DerivativeTerms(
            direction: DerivativeTerms.Direction(rawValue: directionRaw) ?? .long,
            strike: strike, ratio: ratio, underlyingCurrency: underlyingCurrency,
            underlyingISIN: underlyingISIN, underlyingName: underlyingName
        )
    }
}

/// Connects the finance records with the link table.
@MainActor
public enum FinanceRecords {
    /// The record types of the finance area, for the schema.
    public nonisolated static var models: [any PersistentModel.Type] { [StoredRebalanceTarget.self, StoredKnockOutTerms.self] }

    /// Routes the moved link kinds to their records.
    public static func bridge() {
        RecordTable.bridge(StoredRebalanceTarget.self)
        RecordTable.bridge(StoredKnockOutTerms.self)
    }
}
