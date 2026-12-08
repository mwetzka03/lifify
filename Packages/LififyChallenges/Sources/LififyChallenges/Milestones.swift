import Foundation
import LififyCore
import SwiftData

/// What a milestone ladder measures. The app reads each value from its data; nothing is entered.
public enum MilestoneKind: String, Codable, CaseIterable, Identifiable, Sendable {
    /// The market value of the depot, in cents.
    case depotValue
    /// Finished trainings.
    case workouts
    /// Challenge check-offs.
    case checkOffs
    /// The longest running streak in periods.
    case streak

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .depotValue: L("Depotwert", "Portfolio value")
        case .workouts: L("Trainings", "Workouts")
        case .checkOffs: L("Erledigte Challenges", "Checked challenges")
        case .streak: L("Längste Streak", "Longest streak")
        }
    }

    public var symbol: String {
        switch self {
        case .depotValue: "chart.line.uptrend.xyaxis"
        case .workouts: "figure.strengthtraining.traditional"
        case .checkOffs: "checkmark.seal.fill"
        case .streak: "flame.fill"
        }
    }

    /// The steps a new ladder starts with; money in cents.
    public var defaultThresholds: [Int] {
        switch self {
        case .depotValue: [1_000_000, 2_000_000, 5_000_000, 10_000_000, 100_000_000]
        case .workouts: [10, 50, 100, 250, 500]
        case .checkOffs: [50, 100, 500, 1_000, 5_000]
        case .streak: [7, 30, 100, 365]
        }
    }

    /// Whether the values are money.
    public var isMoney: Bool { self == .depotValue }
}

/// One ladder of steps the person chose for a measure, such as 10,000 to 1,000,000 euros of depot.
public struct MilestoneLadder: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var kind: MilestoneKind
    /// The steps in ascending order; money in cents.
    public var thresholds: [Int]

    public init(id: UUID = UUID(), kind: MilestoneKind, thresholds: [Int]? = nil) {
        self.id = id
        self.kind = kind
        self.thresholds = (thresholds ?? kind.defaultThresholds).filter { $0 > 0 }.sorted()
    }
}

/// The values the milestone ladders measure, read by the app from all areas.
public struct MilestoneValues: Equatable, Sendable {
    public var depotCents: Int
    public var workouts: Int
    public var checkOffs: Int
    public var streak: Int

    public init(depotCents: Int, workouts: Int, checkOffs: Int, streak: Int) {
        self.depotCents = depotCents
        self.workouts = workouts
        self.checkOffs = checkOffs
        self.streak = streak
    }

    /// The value one kind measures.
    public func value(of kind: MilestoneKind) -> Int {
        switch kind {
        case .depotValue: depotCents
        case .workouts: workouts
        case .checkOffs: checkOffs
        case .streak: streak
        }
    }
}

/// Rewards of milestone steps: they grow with each step of a ladder.
public enum MilestoneRules {
    /// The XP of the step at an index: 100, 250, 500, 1,000, 2,500, then 5,000.
    public static func xp(stepIndex: Int) -> Int {
        let ladder = [100, 250, 500, 1_000, 2_500, 5_000]
        return ladder[min(max(stepIndex, 0), ladder.count - 1)]
    }

    /// The coins of the step at an index: a fifth of its XP.
    public static func coins(stepIndex: Int) -> Int {
        xp(stepIndex: stepIndex) / 5
    }

    /// The steps a value reaches that are not marked reached yet.
    public static func newlyReached(_ ladder: MilestoneLadder, value: Int, reached: Set<Int>) -> [Int] {
        ladder.thresholds.filter { value >= $0 && !reached.contains($0) }
    }
}

/// Stores the ladders and when each step was reached. A reached step stays reached, also when the
/// value falls again.
@MainActor
public enum MilestoneStore {
    /// All ladders.
    public static func all() -> [MilestoneLadder] {
        LinkTable.decoded(.milestoneLadders, as: MilestoneLadder.self)
            .values
            .sorted { ($0.kind.rawValue, $0.id.uuidString) < ($1.kind.rawValue, $1.id.uuidString) }
    }

    /// Adds or replaces a ladder.
    public static func save(_ ladder: MilestoneLadder) {
        var map = LinkTable.decoded(.milestoneLadders, as: MilestoneLadder.self)
        map[ladder.id.uuidString] = ladder
        LinkTable.replaceEncoded(.milestoneLadders, with: map)
    }

    /// Removes a ladder with its reached steps.
    public static func remove(_ id: UUID) {
        var map = LinkTable.decoded(.milestoneLadders, as: MilestoneLadder.self)
        map.removeValue(forKey: id.uuidString)
        LinkTable.replaceEncoded(.milestoneLadders, with: map)
        let reached = LinkTable.map(.milestoneReached).filter { !$0.key.hasPrefix(id.uuidString + "|") }
        LinkTable.replace(.milestoneReached, with: reached)
    }

    /// The reached steps of a ladder with their day.
    public static func reached(_ ladder: MilestoneLadder) -> [Int: Date] {
        var result: [Int: Date] = [:]
        for (key, value) in LinkTable.map(.milestoneReached) where key.hasPrefix(ladder.id.uuidString + "|") {
            guard let threshold = Int(key.dropFirst(ladder.id.uuidString.count + 1)),
                  let seconds = Double(value) else { continue }
            result[threshold] = Date(timeIntervalSince1970: seconds)
        }
        return result
    }

    /// The XP of all reached steps that still belong to a ladder.
    public static func earnedXP() -> Int {
        all().reduce(0) { sum, ladder in
            let reached = reached(ladder)
            return sum + ladder.thresholds.enumerated().reduce(0) { inner, step in
                inner + (reached[step.element] != nil ? MilestoneRules.xp(stepIndex: step.offset) : 0)
            }
        }
    }

    /// Adds the usual ladders once, when the person has none yet.
    ///
    /// - Parameter hasDepot: Whether a depot exists, so the depot ladder makes sense.
    public static func seedIfEmpty(hasDepot: Bool) {
        guard LinkTable.map(.milestoneLadders).isEmpty, LinkTable.map(.levelRewarded)["seeded"] == nil else { return }
        let kinds: [MilestoneKind] = (hasDepot ? [.depotValue] : []) + [.workouts, .checkOffs, .streak]
        kinds.forEach { save(MilestoneLadder(kind: $0)) }
        LinkTable.set(.levelRewarded, key: "seeded", value: "1")
    }

    /// Marks new steps reached and pays their coins.
    ///
    /// On the very first check, steps already reached count for XP but pay no coins, so the start
    /// does not flood the wallet with old achievements.
    ///
    /// - Parameters:
    ///   - values: The current values.
    ///   - context: The database context.
    ///   - now: The day the steps are reached.
    /// - Returns: The steps reached now, as ladder and threshold.
    @discardableResult
    public static func settle(values: MilestoneValues, context: ModelContext, now: Date = AppClock.now) -> [(MilestoneLadder, Int)] {
        let firstCheck = LinkTable.map(.levelRewarded)["milestones"] == nil
        var newly: [(MilestoneLadder, Int)] = []
        var map = LinkTable.map(.milestoneReached)
        for ladder in all() {
            let reached = Set(reached(ladder).keys)
            for threshold in MilestoneRules.newlyReached(ladder, value: values.value(of: ladder.kind), reached: reached) {
                map["\(ladder.id.uuidString)|\(threshold)"] = String(now.timeIntervalSince1970)
                newly.append((ladder, threshold))
                guard !firstCheck, let index = ladder.thresholds.firstIndex(of: threshold) else { continue }
                context.insert(CoinTransaction(
                    date: now,
                    title: "\(L("Meilenstein", "Milestone")): \(ladder.kind.title) · \(MilestoneFormat.value(threshold, kind: ladder.kind))",
                    amount: MilestoneRules.coins(stepIndex: index)
                ))
            }
        }
        LinkTable.replace(.milestoneReached, with: map)
        LinkTable.set(.levelRewarded, key: "milestones", value: "1")
        if !newly.isEmpty { try? context.save() }
        return newly
    }
}

/// Writes milestone values for people: euros for money, plain numbers otherwise.
public enum MilestoneFormat {
    /// A value of a kind, such as "10.000 €" or "250".
    public static func value(_ value: Int, kind: MilestoneKind) -> String {
        if kind.isMoney {
            return (Double(value) / 100).formatted(.currency(code: "EUR").precision(.fractionLength(0)).locale(Locale(identifier: "de_DE")))
        }
        return value.formatted()
    }
}
