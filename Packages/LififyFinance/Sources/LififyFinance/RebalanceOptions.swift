import Foundation
import LififyCore

/// The settings of the rebalancing: tolerance, anchor, weekly savings money, and which classes
/// the savings rates may feed.
///
/// They live in the rebalancing table under the `option:` prefix, so they travel with the
/// finance backup like the targets and need no new table. A missing row keeps the standard.
@MainActor
public enum RebalanceOptions {
    private static let tolerance = "option:tolerance"
    private static let anchorPrefix = "option:anchor:"
    private static let anchorRate = "option:anchorRate"
    private static let weeklyBudget = "option:weeklyBudget"
    private static let stocks = "option:saveStocks"
    private static let crypto = "option:saveCrypto"

    /// The largest gap that still counts as within range, in basis points.
    public static var toleranceBasisPoints: Int {
        get { stored[tolerance] ?? Rebalancing.standardToleranceBasisPoints }
        set { store(tolerance, newValue == Rebalancing.standardToleranceBasisPoints ? nil : min(max(newValue, 1), 1_000)) }
    }

    /// The ISIN of the anchor position, or `nil` without one.
    public static var anchor: String? {
        get { stored.keys.first { $0.hasPrefix(anchorPrefix) }.map { String($0.dropFirst(anchorPrefix.count)) } }
        set {
            for key in stored.keys where key.hasPrefix(anchorPrefix) { store(key, nil) }
            if let newValue { store(anchorPrefix + newValue, 1) }
        }
    }

    /// The anchor's weekly savings rate in cents.
    public static var anchorWeeklyCents: Int {
        get { stored[anchorRate] ?? 0 }
        set { store(anchorRate, newValue > 0 ? newValue : nil) }
    }

    /// The most the owner saves per week, or `nil` to use today's plans.
    public static var weeklyBudgetCents: Int? {
        get { stored[weeklyBudget] }
        set { store(weeklyBudget, newValue.flatMap { $0 > 0 ? $0 : nil }) }
    }

    /// Whether the savings rates may also feed stocks.
    public static var savesStocks: Bool {
        get { stored[stocks] == 1 }
        set { store(stocks, newValue ? 1 : nil) }
    }

    /// Whether the savings rates may also feed crypto.
    public static var savesCrypto: Bool {
        get { stored[crypto] == 1 }
        set { store(crypto, newValue ? 1 : nil) }
    }

    /// The classes the savings rates feed: always funds, stocks and crypto when switched on.
    public static var savedClasses: Set<AssetClass> {
        var classes: Set<AssetClass> = [.etf]
        if savesStocks { classes.insert(.stock) }
        if savesCrypto { classes.insert(.crypto) }
        return classes
    }

    private static var stored: [String: Int] { RecordTable.map(StoredRebalanceTarget.self) }

    /// Writes or removes one option row.
    private static func store(_ key: String, _ value: Int?) {
        RecordTable.set(StoredRebalanceTarget.self, key: key, value: value)
    }
}

/// A point where the target split does not fit the class or country targets.
public enum RebalanceWarning: Equatable, Identifiable, Sendable {
    /// The class targets do not add up to 100 %.
    case classSum(Int)
    /// The positions of a class do not add up to the whole class.
    case classSplit(AssetClass, Int)
    /// The target split gives a country another share than its target.
    case country(label: String, projected: Int, target: Int)
    /// The country targets add up to more than 100 %.
    case countrySum(Int)

    public var id: String {
        switch self {
        case .classSum: "classSum"
        case let .classSplit(kind, _): "class-\(kind.rawValue)"
        case let .country(label, _, _): "country-\(label)"
        case .countrySum: "countrySum"
        }
    }
}

/// Spreads the class targets over the positions so the depot also meets the country targets,
/// and names where the split and the targets disagree.
public enum CountryWeighting {
    /// Sets the position targets from class and country targets.
    ///
    /// Each class starts from today's weights of its positions. Then, round by round, a position
    /// grows when it holds countries that are short of their target and shrinks when it holds
    /// countries above it (the factor is target ÷ reached, weighted by how much of the position
    /// is in that country). After each round every class is scaled back to its target, so the
    /// class targets always hold and only the split inside a class moves.
    ///
    /// - Parameters:
    ///   - values: Today's value of each position by ISIN.
    ///   - classes: The class of each position by ISIN.
    ///   - classTargets: The class shares of the depot, in basis points.
    ///   - exposure: The share of each position in each targeted country (1 is the whole position).
    ///   - countryTargets: The country targets by code, in basis points.
    /// - Returns: The target of every position, in basis points of the depot.
    public static func distribute(values: [String: Int], classes: [String: AssetClass], classTargets: [AssetClass: Int],
                                  exposure: [String: [String: Double]], countryTargets: [String: Int]) -> [String: Int] {
        var weights = startWeights(values: values, classes: classes, classTargets: classTargets)
        for _ in 0..<200 {
            let reached = projected(weights: weights, exposure: exposure, codes: Array(countryTargets.keys))
            for (isin, weight) in weights {
                weights[isin] = weight * factor(exposure[isin] ?? [:], targets: countryTargets, reached: reached)
            }
            weights = rescale(weights, classes: classes, classTargets: classTargets)
        }
        return rounded(weights, classes: classes, classTargets: classTargets)
    }

    /// The country shares a target split gives, in basis points.
    public static func projected(weights: [String: Double], exposure: [String: [String: Double]], codes: [String]) -> [String: Double] {
        codes.reduce(into: [String: Double]()) { result, code in
            result[code] = weights.reduce(0) { $0 + $1.value * (exposure[$1.key]?[code] ?? 0) }
        }
    }

    /// The warnings for a target split.
    ///
    /// - Parameters:
    ///   - targets: The position targets by ISIN.
    ///   - classes: The class of each position by ISIN.
    ///   - classTargets: The class targets.
    ///   - exposure: The share of each position in each targeted country.
    ///   - countryTargets: The country targets by code.
    ///   - labels: The display name of each country code.
    ///   - tolerance: The largest gap that still counts as within range.
    /// - Returns: The disagreements, class sums first.
    public static func warnings(targets: [String: Int], classes: [String: AssetClass], classTargets: [AssetClass: Int],
                                exposure: [String: [String: Double]], countryTargets: [String: Int],
                                labels: [String: String], tolerance: Int) -> [RebalanceWarning] {
        var result: [RebalanceWarning] = []
        let classSum = classTargets.values.reduce(0, +)
        if classSum > 0, classSum != 10_000 { result.append(.classSum(classSum)) }
        for kind in AssetClass.allCases {
            guard let target = classTargets[kind], target > 0 else { continue }
            let split = targets.filter { classes[$0.key] == kind }.values.reduce(0, +)
            let share = ClassSplit.classShare(depotShare: split, classTarget: target)
            if abs(share - 10_000) > 10 { result.append(.classSplit(kind, share)) }
        }
        let countrySum = countryTargets.values.reduce(0, +)
        if countrySum > 10_000 { result.append(.countrySum(countrySum)) }
        let reached = projected(weights: targets.mapValues(Double.init), exposure: exposure, codes: Array(countryTargets.keys))
        for (code, target) in countryTargets.sorted(by: { $0.value > $1.value }) {
            let value = Int((reached[code] ?? 0).rounded())
            if abs(value - target) > tolerance { result.append(.country(label: labels[code] ?? code, projected: value, target: target)) }
        }
        return result
    }

    /// Today's weights inside each class, scaled to the class target; equal parts without value.
    static func startWeights(values: [String: Int], classes: [String: AssetClass], classTargets: [AssetClass: Int]) -> [String: Double] {
        let start = values.reduce(into: [String: Double]()) { result, entry in
            guard classes[entry.key] != nil else { return }
            result[entry.key] = Double(max(entry.value, 1))
        }
        return rescale(start, classes: classes, classTargets: classTargets)
    }

    /// The growth factor of one position for one round, kept between 0.8 and 1.25 so the
    /// rounds settle instead of swinging.
    static func factor(_ shares: [String: Double], targets: [String: Int], reached: [String: Double]) -> Double {
        let raw = shares.reduce(1.0) { result, entry in
            guard let target = targets[entry.key], let value = reached[entry.key], value > 0, target > 0 else { return result }
            return result * pow(Double(target) / value, entry.value)
        }
        return min(max(raw, 0.8), 1.25)
    }

    /// Scales the weights of each class to its target.
    static func rescale(_ weights: [String: Double], classes: [String: AssetClass], classTargets: [AssetClass: Int]) -> [String: Double] {
        var result = weights
        for kind in AssetClass.allCases {
            let members = weights.filter { classes[$0.key] == kind }
            let sum = members.values.reduce(0, +)
            let target = Double(classTargets[kind] ?? 0)
            for (isin, weight) in members { result[isin] = sum > 0 ? weight / sum * target : 0 }
        }
        return result
    }

    /// Whole basis points that add up to each class target exactly.
    static func rounded(_ weights: [String: Double], classes: [String: AssetClass], classTargets: [AssetClass: Int]) -> [String: Int] {
        AssetClass.allCases.reduce(into: [String: Int]()) { result, kind in
            let members = weights.filter { classes[$0.key] == kind }
            let scaled = ClassSplit.scale(current: members.mapValues { Int(($0 * 1_000).rounded()) },
                                          values: members.mapValues { _ in 1 }, to: classTargets[kind] ?? 0)
            result.merge(scaled) { $1 }
        }
    }
}
