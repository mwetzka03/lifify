import Foundation
import LififyCore

/// How the price of a reward bought by time grows with its minutes.
///
/// The reward's price is its price per hour. Each curve splits the time into bands and
/// charges every band at its own share of that price, so a longer time never costs less
/// than a shorter one.
public enum TimedRewardCurve: String, CaseIterable, Sendable {
    /// Every minute costs the same.
    case linear
    /// Longer times get cheaper per hour: from 2 h 90 %, from 4 h 80 % of the price.
    case discount
    /// Longer times get dearer per hour: from 2 h 125 %, from 4 h 150 % of the price.
    case surcharge

    /// The bands of the curve: the minute a band starts at and its share of the price in percent.
    var bands: [(from: Int, percent: Int)] {
        switch self {
        case .linear: [(0, 100)]
        case .discount: [(0, 100), (120, 90), (240, 80)]
        case .surcharge: [(0, 100), (120, 125), (240, 150)]
        }
    }
}

/// The price rules of shop rewards bought by time with a slider.
public enum TimedRewardPricing {
    /// The shortest time on the slider in minutes.
    public static let minimumMinutes = 5
    /// The longest time on the slider in minutes (8 h).
    public static let maximumMinutes = 480
    /// The step between slider positions after the first one, in minutes.
    public static let stepMinutes = 15

    /// The times the slider offers: 5 min, then every 15 min from 15 min to 8 h.
    public static let steps: [Int] = [minimumMinutes] + Array(stride(from: stepMinutes, through: maximumMinutes, by: stepMinutes))

    /// The coins a time costs.
    ///
    /// - Parameters:
    ///   - minutes: The chosen time; clamped to the slider's range.
    ///   - pricePerHour: The reward's price, read as coins per hour.
    ///   - curve: How the price per hour changes with longer times.
    /// - Returns: The cost, rounded up to whole coins and at least 1 when the price is positive.
    public static func price(minutes: Int, pricePerHour: Int, curve: TimedRewardCurve) -> Int {
        guard pricePerHour > 0 else { return 0 }
        let clamped = min(max(minutes, minimumMinutes), maximumMinutes)
        let weightedMinutes = weightedPercentMinutes(clamped, curve: curve)
        // Weighted minutes carry the band percent, so divide by 60 min × 100 %.
        let coins = (weightedMinutes * pricePerHour + 5_999) / 6_000
        return max(coins, 1)
    }

    /// Sums each band's minutes times its percent.
    private static func weightedPercentMinutes(_ minutes: Int, curve: TimedRewardCurve) -> Int {
        let bands = curve.bands
        return bands.indices.reduce(0) { total, index in
            let start = bands[index].from
            let end = index + 1 < bands.count ? bands[index + 1].from : Int.max
            let inBand = max(0, min(minutes, end) - start)
            return total + inBand * bands[index].percent
        }
    }
}

/// Stores which rewards are bought by time and with which curve.
@MainActor
public enum TimedRewardStore {
    /// The curve of a reward bought by time, or nil when its price is fixed.
    public static func curve(for rewardID: UUID) -> TimedRewardCurve? {
        LinkTable.map(.rewardTiming)[rewardID.uuidString].flatMap(TimedRewardCurve.init(rawValue:))
    }

    /// Turns buying by time on with a curve, or off with nil.
    public static func setCurve(_ curve: TimedRewardCurve?, for rewardID: UUID) {
        LinkTable.set(.rewardTiming, key: rewardID.uuidString, value: curve?.rawValue)
    }
}
