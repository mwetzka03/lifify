import Foundation

/// The depot split by country, sector, or currency of the companies inside the funds.
///
/// Like the look-through, a fund contributes value × leverage × weight of each holding to that
/// holding's country, sector, or currency. Single stocks, holdings without the column, and the
/// part of a fund its list does not cover count as "unknown", so the total stays the depot.
public enum DepotBreakdown {
    /// What the depot is split by.
    public enum Dimension: String, CaseIterable, Identifiable, Sendable {
        case country, sector, currency

        public var id: String { rawValue }

        /// The value of a holding for this dimension.
        func value(of item: FundConstituent) -> String? {
            switch self {
            case .country: item.country
            case .sector: item.sector
            case .currency: item.currency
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
        guard let constituents = position.constituents else { return ([:], Double(position.valueCents)) }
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
