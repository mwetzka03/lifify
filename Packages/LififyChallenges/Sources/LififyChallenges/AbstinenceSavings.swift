import Foundation
import LififyCore

/// What one unit of the thing given up costs and how long it lasts, such as a pack of cigarettes
/// for 8 € that lasts two days. An abstinence with this setting shows the money it saved.
public struct AbstinenceSavings: Codable, Equatable, Sendable {
    /// The price of one unit in cents.
    public var priceCents: Int
    /// What one unit is called, such as "Schachtel"; may be empty.
    public var unitName: String
    /// How long one unit lasted, in hours.
    public var lastsHours: Double

    public init(priceCents: Int, unitName: String = "", lastsHours: Double) {
        self.priceCents = priceCents
        self.unitName = unitName
        self.lastsHours = lastsHours
    }

    /// Whether the values allow a calculation.
    public var isUsable: Bool { priceCents > 0 && lastsHours > 0 }

    /// The money saved over a clean time, in whole cents, rounded down: the units not used times
    /// their price. Two days clean with a pack of 8 € per two days saves 8 €.
    public func saved(over seconds: TimeInterval) -> Int {
        guard isUsable, seconds > 0 else { return 0 }
        return Int((Double(priceCents) * seconds / (lastsHours * 3_600)).rounded(.down))
    }

    /// The money saved per 30 days, to show what the habit cost a month.
    public var perMonth: Int { saved(over: 30 * 86_400) }
}

/// The savings of an abstinence over its running run and over all its clean time.
public struct AbstinenceSavingsSummary: Equatable, Sendable {
    /// Saved since the running run started.
    public let currentRun: Int
    /// Saved over every run, the ended ones and the running one.
    public let total: Int
}

/// Stores the savings setting of each abstinence and adds up what it saved.
@MainActor
public enum AbstinenceSavingsStore {
    /// The savings setting of a challenge, nil when it does not show savings.
    public static func savings(for challengeID: UUID) -> AbstinenceSavings? {
        LinkTable.decoded(.abstinenceSavings, as: AbstinenceSavings.self)[challengeID.uuidString]
    }

    /// Stores or removes the savings setting of a challenge.
    public static func set(_ savings: AbstinenceSavings?, for challengeID: UUID) {
        let value = savings.flatMap { StableJSON.string($0) }
        LinkTable.set(.abstinenceSavings, key: challengeID.uuidString, value: value)
    }

    /// What an abstinence saved: in the running run and over all runs, from the relapses' lengths.
    ///
    /// - Parameters:
    ///   - challenge: The abstinence challenge.
    ///   - now: The time to count up to.
    /// - Returns: The savings, or nil when the challenge has no usable savings setting.
    public static func summary(for challenge: ChallengeItem, now: Date = AppClock.now) -> AbstinenceSavingsSummary? {
        guard let savings = savings(for: challenge.id), savings.isUsable else { return nil }
        let start = challenge.startDate ?? challenge.createdAt
        let running = max(now.timeIntervalSince(start), 0)
        let ended = AbstinenceSettings.relapses(for: challenge.id).reduce(0) { $0 + max($1.lasted, 0) }
        return AbstinenceSavingsSummary(currentRun: savings.saved(over: running), total: savings.saved(over: running + ended))
    }
}
