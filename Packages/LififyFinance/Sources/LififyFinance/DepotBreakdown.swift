import Foundation
import LififyCore

/// The depot split by country, sector, or currency of the companies inside the funds.
///
/// Like the look-through, a fund contributes value × leverage × weight of each holding to that
/// holding's country, sector, or currency. Names are merged across providers (``CountryNames``,
/// ``SectorNames``). A single stock counts with the country of its ISIN and its profile's sector
/// and currency; crypto counts as its own "Crypto" line. Holdings without the column, and the
/// part of a fund its list does not cover, count as "unknown", so the total stays the depot.
public enum DepotBreakdown {
    /// What the depot is split by.
    public enum Dimension: String, CaseIterable, Identifiable, Sendable {
        case country, sector, currency

        public var id: String { rawValue }

        /// The value of a holding for this dimension, with the providers' names merged.
        func value(of item: FundConstituent) -> String? {
            switch self {
            case .country: item.country.map(CountryNames.display)
            case .sector: item.sector.map(SectorNames.display)
            case .currency: item.currency
            }
        }

        /// The value of a single security for this dimension; a position without a profile (a
        /// fund without holdings) has none, since a fund's ISIN names only where it is domiciled.
        func value(isin: String, profile: SecurityProfile?) -> String? {
            guard let profile else { return nil }
            if profile.isCrypto { return Strings.Finance.crypto }
            switch self {
            case .country: return CountryNames.country(ofISIN: isin)
            case .sector: return profile.sector.map(SectorNames.display)
            case .currency: return profile.currency
            }
        }
    }

    /// Splits the depot by a dimension.
    ///
    /// - Parameters:
    ///   - positions: The depot positions with their holdings.
    ///   - dimension: Country, sector, or currency.
    ///   - unknownTitle: The label of the part without an answer.
    ///   - funds: The ISINs treated as funds; a fund without the column is named as missing.
    /// - Returns: The lines, largest first, the unknown part last; `uncoveredFunds` names the
    ///   funds whose holdings file has no such column or that have no holdings at all.
    public static func analyze(
        _ positions: [LookThroughPosition],
        by dimension: Dimension,
        unknownTitle: String,
        funds: Set<String> = []
    ) -> LookThroughResult {
        let total = Double(positions.reduce(0) { $0 + $1.valueCents })
        guard total > 0 else { return LookThroughResult() }
        var parts: [String: Double] = [:]
        var unknown = 0.0
        for position in positions {
            let split = self.split(position, by: dimension)
            split.known.forEach { parts[$0.key, default: 0] += $0.value }
            unknown += split.unknown
        }
        var result = lines(parts, unknown: unknown, total: total, unknownTitle: unknownTitle)
        result.hasLeverage = positions.contains { $0.constituents != nil && $0.leverage > 1 }
        result.uncoveredFunds = positions
            .filter { funds.contains($0.isin) && !($0.constituents ?? []).contains { dimension.value(of: $0) != nil } }
            .map(\.name)
        return result
    }

    /// One position's amounts per answer, and the amount without one.
    private static func split(_ position: LookThroughPosition, by dimension: Dimension) -> (known: [String: Double], unknown: Double) {
        guard let constituents = position.constituents else {
            let value = Double(position.valueCents)
            guard let label = dimension.value(isin: position.isin, profile: position.profile) else { return ([:], value) }
            return ([label: value], 0)
        }
        let value = Double(position.valueCents) * position.leverage
        var known: [String: Double] = [:]
        var unknown = value * max(0, 1 - constituents.reduce(0) { $0 + $1.weight })
        for item in constituents {
            if let label = dimension.value(of: item) {
                known[label, default: 0] += value * item.weight
            } else {
                unknown += value * item.weight
            }
        }
        return (known, unknown)
    }

    /// The lines, largest first, with the unknown part last.
    private static func lines(_ parts: [String: Double], unknown: Double, total: Double, unknownTitle: String) -> LookThroughResult {
        var rows = parts
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .map { LookThroughLine(id: $0.key, label: $0.key, cents: Int($0.value.rounded()), fraction: $0.value / total, isOther: false) }
        if unknown >= 0.5 {
            rows.append(LookThroughLine(id: "unknown", label: unknownTitle, cents: Int(unknown.rounded()), fraction: unknown / total, isOther: true))
        }
        return LookThroughResult(lines: rows, totalFraction: rows.reduce(0) { $0 + $1.fraction })
    }
}

/// How far two funds hold the same companies.
public enum FundOverlap {
    /// The overlap of two funds: the sum over all companies of the smaller weight.
    ///
    /// Companies merge as in the look-through (ISIN, then ticker, then name), so share classes of
    /// one company count together. 1 means the same holdings in the same weights.
    public static func overlap(_ first: [FundConstituent], _ second: [FundConstituent]) -> Double {
        var merger = CompanyMerger()
        var weights: [Int: (first: Double, second: Double)] = [:]
        for item in first {
            let group = merger.add(name: item.name, isin: item.isin, ticker: item.ticker, cents: 0)
            weights[group, default: (0, 0)].first += item.weight
        }
        for item in second {
            let group = merger.add(name: item.name, isin: item.isin, ticker: item.ticker, cents: 0)
            weights[group, default: (0, 0)].second += item.weight
        }
        return weights.values.reduce(0) { $0 + min($1.first, $1.second) }
    }

    /// The overlap of every pair of funds; the diagonal is 1.
    ///
    /// - Parameter funds: The funds' holdings, in the order of the matrix.
    /// - Returns: A square matrix of overlaps from 0 to 1.
    public static func matrix(_ funds: [[FundConstituent]]) -> [[Double]] {
        funds.indices.map { row in
            funds.indices.map { column in
                row == column ? 1 : overlap(funds[row], funds[column])
            }
        }
    }
}

extension LookThroughPosition {
    /// The look-through positions of valued holdings: funds with their stored holdings, single
    /// securities with their profile (crypto and the ISIN country are known without one).
    ///
    /// - Parameters:
    ///   - valued: The holdings with their value in cents.
    ///   - funds: The ISINs that are funds.
    @MainActor
    public static func make(_ valued: [(PortfolioHolding, Int)], funds: Set<String>) -> [LookThroughPosition] {
        valued.map { holding, cents in
            LookThroughPosition(
                name: holding.name,
                isin: holding.symbol,
                valueCents: cents,
                constituents: FundCompositionStore.composition(isin: holding.symbol, name: holding.name)?.constituents,
                leverage: FundSource.leverage(name: holding.name),
                profile: funds.contains(holding.symbol) ? nil : SecurityProfileStore.profile(isin: holding.symbol) ?? SecurityProfile()
            )
        }
    }
}

/// One country target against today's share of the depot.
public struct CountryCheck: Identifiable, Equatable, Sendable {
    public let code: String
    public let label: String
    public let targetBasisPoints: Int
    /// Today's share, where 1 is 100 %.
    public let fraction: Double
    /// The position with the largest share of this country, which a purchase would raise most.
    public let strongestPosition: String?

    public var id: String { code }
    /// Target minus today, in percentage points; positive means too little.
    public var gapPoints: Double { Double(targetBasisPoints) / 100 - fraction * 100 }
}

extension DepotBreakdown {
    /// Compares country targets with today's country split.
    ///
    /// - Parameters:
    ///   - targets: The targets by ISO code, in basis points.
    ///   - positions: The look-through positions.
    /// - Returns: One check per target, in the order of the largest target first.
    public static func countryChecks(targets: [String: Int], positions: [LookThroughPosition]) -> [CountryCheck] {
        let split = analyze(positions, by: .country, unknownTitle: "")
        return targets.sorted { $0.value > $1.value }.map { code, target in
            let label = CountryNames.display(code: code) ?? code
            let fraction = split.lines.first { !$0.isOther && $0.label == label }?.fraction ?? 0
            let strongest = positions.max { countryShare(label, in: $0) < countryShare(label, in: $1) }
            let hasShare = strongest.map { countryShare(label, in: $0) > 0 } ?? false
            return CountryCheck(code: code, label: label, targetBasisPoints: target, fraction: fraction,
                                strongestPosition: hasShare ? strongest?.name : nil)
        }
    }

    /// The share of a country inside one position, where 1 is the whole position.
    static func countryShare(_ label: String, in position: LookThroughPosition) -> Double {
        guard let constituents = position.constituents else {
            return Dimension.country.value(isin: position.isin, profile: position.profile) == label ? 1 : 0
        }
        return constituents.filter { Dimension.country.value(of: $0) == label }.reduce(0) { $0 + $1.weight }
    }

    /// The countries of the depot with at least one percent and today's share in basis points,
    /// for picking a target that starts at today's value.
    public static func countryCodes(positions: [LookThroughPosition]) -> [(code: String, label: String, basisPoints: Int)] {
        analyze(positions, by: .country, unknownTitle: "").lines
            .filter { !$0.isOther && $0.fraction >= 0.01 }
            .compactMap { line in
                CountryNames.code(for: line.label).map { (code: $0, label: line.label, basisPoints: Int((line.fraction * 10_000).rounded())) }
            }
    }
}

/// One company two funds both hold, with its weight in each, where 1 is the whole fund.
public struct SharedCompany: Identifiable, Equatable, Sendable {
    public let name: String
    public let firstWeight: Double
    public let secondWeight: Double

    public var id: String { name }
    /// What this company adds to the pair's overlap: the smaller of the two weights.
    public var overlap: Double { min(firstWeight, secondWeight) }
}

extension FundOverlap {
    /// The companies two funds both hold, the largest shared part first.
    ///
    /// Companies merge as in `overlap(_:_:)`, so the shared parts add up to the pair's overlap.
    /// - Parameters:
    ///   - first: The first fund's holdings.
    ///   - second: The second fund's holdings.
    /// - Returns: Every company with a weight in both funds.
    public static func sharedCompanies(_ first: [FundConstituent], _ second: [FundConstituent]) -> [SharedCompany] {
        var merger = CompanyMerger()
        var weights: [Int: (first: Double, second: Double)] = [:]
        for item in first {
            weights[merger.add(name: item.name, isin: item.isin, ticker: item.ticker, cents: 0), default: (0, 0)].first += item.weight
        }
        for item in second {
            weights[merger.add(name: item.name, isin: item.isin, ticker: item.ticker, cents: 0), default: (0, 0)].second += item.weight
        }
        return weights
            .filter { $0.value.first > 0 && $0.value.second > 0 }
            .map { SharedCompany(name: merger.groups[$0.key].label, firstWeight: $0.value.first, secondWeight: $0.value.second) }
            .sorted { $0.overlap > $1.overlap }
    }
}

/// Two funds and how far they hold the same companies.
public struct FundOverlapPair: Identifiable, Equatable, Sendable {
    public let first: String
    public let second: String
    /// The overlap, where 1 means the same companies in the same weights.
    public let overlap: Double

    public var id: String { "\(first)|\(second)" }

    /// How the overlap reads: strong from 50 %, medium from 20 %, otherwise low.
    public var level: Level {
        overlap >= 0.5 ? .strong : overlap >= 0.2 ? .medium : .low
    }

    /// The three grades of an overlap.
    public enum Level: Sendable {
        case strong, medium, low
    }
}

extension FundOverlap {
    /// Every pair of funds once, the largest overlap first.
    ///
    /// - Parameter funds: The funds' names and holdings.
    /// - Returns: One pair per combination of two funds.
    public static func pairs(_ funds: [(name: String, constituents: [FundConstituent])]) -> [FundOverlapPair] {
        let matrix = matrix(funds.map(\.constituents))
        var result: [FundOverlapPair] = []
        for row in funds.indices {
            for column in funds.indices where column > row {
                result.append(FundOverlapPair(first: funds[row].name, second: funds[column].name, overlap: matrix[row][column]))
            }
        }
        return result.sorted { $0.overlap > $1.overlap }
    }
}
