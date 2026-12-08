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
    /// All steps Apple Health has counted.
    case steps
    /// The most steps in one calendar month.
    case stepsMonth
    /// The most steps in one calendar year.
    case stepsYear
    /// A value the person keeps up to date, such as books read.
    case custom

    public var id: String { rawValue }

    /// Built-in ladders exist on their own when their data exists; only `custom` is made by hand.
    public var isBuiltIn: Bool { self != .custom }

    public var title: String {
        switch self {
        case .depotValue: L("Depotwert", "Portfolio value")
        case .workouts: L("Trainings", "Workouts")
        case .checkOffs: L("Erledigte Challenges", "Checked challenges")
        case .streak: L("Längste Streak", "Longest streak")
        case .steps: L("Schritte gesamt", "Total steps")
        case .stepsMonth: L("Schritte im Monat", "Steps in a month")
        case .stepsYear: L("Schritte im Jahr", "Steps in a year")
        case .custom: L("Eigener Meilenstein", "Own milestone")
        }
    }

    public var symbol: String {
        switch self {
        case .depotValue: "chart.line.uptrend.xyaxis"
        case .workouts: "figure.strengthtraining.traditional"
        case .checkOffs: "checkmark.seal.fill"
        case .streak: "flame.fill"
        case .steps: "figure.walk"
        case .stepsMonth: "calendar"
        case .stepsYear: "calendar.circle"
        case .custom: "flag.checkered"
        }
    }

    /// The steps a new ladder starts with; money in cents.
    public var defaultThresholds: [Int] {
        switch self {
        // 10,000 € steps up to 100,000 €, then 50,000 € steps up to 1,000,000 €, in cents.
        case .depotValue: Array(stride(from: 1_000_000, through: 10_000_000, by: 1_000_000)) + Array(stride(from: 15_000_000, through: 100_000_000, by: 5_000_000))
        case .workouts: [10, 50, 100, 250, 500]
        case .checkOffs: [50, 100, 500, 1_000, 5_000]
        case .streak: [7, 30, 100, 365]
        case .steps: []
        case .stepsMonth: [150_000, 200_000, 250_000, 300_000, 400_000, 500_000]
        case .stepsYear: [1_000_000, 1_500_000, 2_000_000, 2_500_000, 3_000_000, 4_000_000, 5_000_000]
        case .custom: [10, 25, 50, 100]
        }
    }

    /// Whether the values are money.
    public var isMoney: Bool { self == .depotValue }

    /// Kinds that climb in even steps without an end: all steps by 5 million.
    public var defaultStepSize: Int? {
        self == .steps ? 5_000_000 : nil
    }

    /// The area a milestone belongs to on the board.
    public var area: MilestoneArea {
        switch self {
        case .checkOffs, .streak, .custom: .general
        case .depotValue: .finance
        case .workouts, .steps, .stepsMonth, .stepsYear: .health
        }
    }
}

/// The folding boxes of the milestones board.
public enum MilestoneArea: String, CaseIterable, Identifiable, Sendable {
    case general
    case finance
    case health

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .general: L("Allgemein", "General")
        case .finance: L("Finanzen", "Finance")
        case .health: L("Gesundheit", "Health")
        }
    }

    public var symbol: String {
        switch self {
        case .general: "star.fill"
        case .finance: "eurosign.circle.fill"
        case .health: "heart.fill"
        }
    }
}

/// What a milestone's reward leans to: mostly XP, both, or mostly coins.
public enum MilestoneFocus: String, CaseIterable, Identifiable, Codable, Sendable {
    case xp
    case balanced
    case coins

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .xp: L("Mehr XP", "More XP")
        case .balanced: L("Ausgeglichen", "Balanced")
        case .coins: L("Mehr Coins", "More coins")
        }
    }

    /// The share of the base reward paid as XP and as coins.
    public var factors: (xp: Double, coins: Double) {
        switch self {
        case .xp: (1, 0.05)
        case .balanced: (0.6, 0.3)
        case .coins: (0.25, 0.6)
        }
    }
}

/// One ladder of steps the person chose for a measure, such as 10,000 to 1,000,000 euros of depot.
///
/// Fields added later are optional, so ladders stored before them still read.
public struct MilestoneLadder: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var kind: MilestoneKind
    /// The steps in ascending order; money in cents.
    public var thresholds: [Int]
    /// Hidden built-in ladders stay stored, so they are not made again.
    public var isHidden: Bool?
    /// The difficulty that scales XP and coins; medium when not set.
    public var difficultyRaw: String?
    /// The name of an own milestone.
    public var name: String?
    /// The unit of an own milestone, such as "Bücher".
    public var unit: String?
    /// The value of an own milestone, kept by the person.
    public var ownValue: Int?
    /// Even steps without an end, such as every 10,000 € of depot; `nil` uses `thresholds`.
    public var stepSize: Int?
    /// What the reward leans to; built-in ladders give mostly XP.
    public var focusRaw: String?

    public init(
        id: UUID = UUID(),
        kind: MilestoneKind,
        thresholds: [Int]? = nil,
        difficulty: AbstinenceDifficulty = .medium,
        name: String? = nil,
        unit: String? = nil,
        ownValue: Int? = nil
    ) {
        self.id = id
        self.kind = kind
        self.thresholds = Array(Set((thresholds ?? kind.defaultThresholds).filter { $0 > 0 })).sorted()
        self.difficultyRaw = difficulty.rawValue
        self.name = name
        self.unit = unit
        self.ownValue = ownValue
        self.stepSize = kind.defaultStepSize
    }

    /// What the reward leans to.
    public var focus: MilestoneFocus {
        get { focusRaw.flatMap(MilestoneFocus.init(rawValue:)) ?? .xp }
        set { focusRaw = newValue.rawValue }
    }

    /// The steps to show and check: the fixed ones, or for even steps every multiple up to three
    /// past the value and the highest step reached.
    public func steps(around value: Int, reached: Set<Int> = []) -> [Int] {
        guard let size = stepSize, size > 0 else { return thresholds }
        let top = max(value, reached.max() ?? 0)
        let count = top / size + 3
        return (1...max(count, 3)).map { $0 * size }
    }

    /// The position of a step on the ladder, which sets its reward.
    public func index(of step: Int) -> Int? {
        if let size = stepSize, size > 0 { return step % size == 0 ? step / size - 1 : nil }
        return thresholds.firstIndex(of: step)
    }

    /// The difficulty of the ladder.
    public var difficulty: AbstinenceDifficulty {
        get { difficultyRaw.flatMap(AbstinenceDifficulty.init(rawValue:)) ?? .medium }
        set { difficultyRaw = newValue.rawValue }
    }

    /// The title shown: the own name, or the kind's.
    public var title: String {
        let own = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return own.isEmpty ? kind.title : own
    }

    /// Whether the ladder is hidden.
    public var hidden: Bool { isHidden ?? false }
}

/// The values the milestone ladders measure, read by the app from all areas.
public struct MilestoneValues: Equatable, Sendable {
    public var depotCents: Int
    public var workouts: Int
    public var checkOffs: Int
    public var streak: Int
    public var steps: Int
    public var bestMonthSteps: Int
    public var bestYearSteps: Int

    public init(depotCents: Int, workouts: Int, checkOffs: Int, streak: Int, steps: Int = 0, bestMonthSteps: Int = 0, bestYearSteps: Int = 0) {
        self.depotCents = depotCents
        self.workouts = workouts
        self.checkOffs = checkOffs
        self.streak = streak
        self.steps = steps
        self.bestMonthSteps = bestMonthSteps
        self.bestYearSteps = bestYearSteps
    }

    /// The value a ladder measures; an own milestone brings its own.
    public func value(for ladder: MilestoneLadder) -> Int {
        switch ladder.kind {
        case .depotValue: depotCents
        case .workouts: workouts
        case .checkOffs: checkOffs
        case .streak: streak
        case .steps: steps
        case .stepsMonth: bestMonthSteps
        case .stepsYear: bestYearSteps
        case .custom: ladder.ownValue ?? 0
        }
    }
}

/// The one multiplier per difficulty that scales XP and coins of every milestone step, abstinence
/// included. Easy ×1, medium ×1.5, hard ×2 unless changed in the settings.
@MainActor
public enum MilestoneBonus {
    /// The settings key of a difficulty's multiplier.
    public static func key(_ difficulty: AbstinenceDifficulty) -> String {
        "lifify.milestoneMultiplier.\(difficulty.rawValue)"
    }

    /// The multiplier without a setting.
    public nonisolated static func standard(_ difficulty: AbstinenceDifficulty) -> Double {
        switch difficulty {
        case .easy: 1
        case .medium: 1.5
        case .hard: 2
        }
    }

    /// The multiplier of a difficulty.
    public static func multiplier(_ difficulty: AbstinenceDifficulty) -> Double {
        let stored = AppDefaults.store.double(forKey: key(difficulty))
        return stored > 0 ? stored : standard(difficulty)
    }

    /// Stores a multiplier; zero or less goes back to the standard.
    public static func set(_ value: Double, for difficulty: AbstinenceDifficulty) {
        if value > 0 {
            AppDefaults.store.set(value, forKey: key(difficulty))
        } else {
            AppDefaults.store.removeObject(forKey: key(difficulty))
        }
    }

    /// Scales a base reward by the difficulty.
    public static func scaled(_ base: Int, _ difficulty: AbstinenceDifficulty) -> Int {
        Int((Double(base) * multiplier(difficulty)).rounded())
    }

    /// The base coins of an abstinence step, before the difficulty: 3 for an hour up to 700 for a year.
    public nonisolated static func abstinenceBaseCoins(_ milestone: AbstinenceMilestone) -> Int {
        let table = [3, 5, 10, 15, 25, 40, 80, 130, 200, 700]
        let index = AbstinenceMilestone.allCases.firstIndex(of: milestone) ?? 0
        return table[min(index, table.count - 1)]
    }

    /// The coins of an abstinence step at a difficulty.
    public static func abstinenceCoins(_ milestone: AbstinenceMilestone, _ difficulty: AbstinenceDifficulty) -> Int {
        scaled(abstinenceBaseCoins(milestone), difficulty)
    }
}

/// Rewards of milestone steps: mostly XP, growing with each fixed step, even for even steps, and
/// scaled by difficulty and focus. Kept modest so milestones do not outrun the challenges.
public enum MilestoneRules {
    /// The base reward of the fixed step at an index: 50, 100, 200, 400, 800, then 1,500.
    public static func baseXP(stepIndex: Int) -> Int {
        let ladder = [50, 100, 200, 400, 800, 1_500]
        return ladder[min(max(stepIndex, 0), ladder.count - 1)]
    }

    /// The base reward of one even step, such as another 10,000 € of depot.
    public static let evenStepXP = 150

    /// The XP of the fixed step at an index at a difficulty, for a ladder leaning to XP.
    @MainActor
    public static func xp(stepIndex: Int, difficulty: AbstinenceDifficulty = .easy) -> Int {
        reward(base: baseXP(stepIndex: stepIndex), difficulty: difficulty, focus: .xp).xp
    }

    /// The coins of the fixed step at an index at a difficulty, for a ladder leaning to XP.
    @MainActor
    public static func coins(stepIndex: Int, difficulty: AbstinenceDifficulty = .easy) -> Int {
        reward(base: baseXP(stepIndex: stepIndex), difficulty: difficulty, focus: .xp).coins
    }

    /// XP and coins of one step of a ladder.
    @MainActor
    public static func reward(_ ladder: MilestoneLadder, step: Int) -> (xp: Int, coins: Int) {
        let base = ladder.stepSize != nil ? evenStepXP : baseXP(stepIndex: ladder.index(of: step) ?? 0)
        return reward(base: base, difficulty: ladder.difficulty, focus: ladder.kind.isBuiltIn ? .xp : ladder.focus)
    }

    /// A base reward split by focus and scaled by difficulty.
    @MainActor
    public static func reward(base: Int, difficulty: AbstinenceDifficulty, focus: MilestoneFocus) -> (xp: Int, coins: Int) {
        let scaled = Double(base) * MilestoneBonus.multiplier(difficulty)
        return (Int((scaled * focus.factors.xp).rounded()), Int((scaled * focus.factors.coins).rounded()))
    }

    /// The steps a value reaches that are not marked reached yet.
    public static func newlyReached(_ ladder: MilestoneLadder, value: Int, reached: Set<Int>) -> [Int] {
        ladder.steps(around: value, reached: reached).filter { value >= $0 && !reached.contains($0) }
    }
}

/// Stores the ladders and when each step was reached. A reached step stays reached, also when the
/// value falls again.
@MainActor
public enum MilestoneStore {
    /// All ladders, hidden ones included.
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
            return sum + reached(ladder).keys.reduce(0) { inner, step in
                inner + (ladder.index(of: step) != nil ? MilestoneRules.reward(ladder, step: step).xp : 0)
            }
        }
    }

    /// Makes sure every built-in ladder whose data exists is there, once each; a hidden one stays hidden.
    ///
    /// - Parameter available: The built-in kinds that make sense now, such as the depot only with a depot.
    public static func ensureBuiltIns(available: Set<MilestoneKind>) {
        // Ladders stored before even steps existed move to them once, as the owner asked, and the
        // depot moves from endless 10,000 € steps to its two-part ladder up to 1,000,000 €.
        for var ladder in all() {
            if ladder.stepSize == nil, let size = ladder.kind.defaultStepSize {
                ladder.stepSize = size
                save(ladder)
            } else if ladder.kind == .depotValue, ladder.stepSize != nil {
                ladder.stepSize = nil
                ladder.thresholds = MilestoneKind.depotValue.defaultThresholds
                save(ladder)
            }
        }
        let present = Set(all().map(\.kind))
        for kind in MilestoneKind.allCases where kind.isBuiltIn && available.contains(kind) && !present.contains(kind) {
            save(MilestoneLadder(kind: kind))
        }
    }

    /// The ladders to show: own ones, and built-in ones whose data exists, without hidden ones.
    public static func visible(available: Set<MilestoneKind>) -> [MilestoneLadder] {
        all().filter { !$0.hidden && (!$0.kind.isBuiltIn || available.contains($0.kind)) }
    }

    /// Hides or shows a ladder again.
    public static func setHidden(_ hidden: Bool, for id: UUID) {
        guard var ladder = all().first(where: { $0.id == id }) else { return }
        ladder.isHidden = hidden
        save(ladder)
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
            for threshold in MilestoneRules.newlyReached(ladder, value: values.value(for: ladder), reached: reached) {
                map["\(ladder.id.uuidString)|\(threshold)"] = String(now.timeIntervalSince1970)
                newly.append((ladder, threshold))
                let coins = MilestoneRules.reward(ladder, step: threshold).coins
                guard !firstCheck, coins > 0 else { continue }
                context.insert(CoinTransaction(
                    date: now,
                    title: "\(L("Meilenstein", "Milestone")): \(ladder.title) · \(MilestoneFormat.value(threshold, ladder: ladder))",
                    amount: coins
                ))
            }
        }
        LinkTable.replace(.milestoneReached, with: map)
        LinkTable.set(.levelRewarded, key: "milestones", value: "1")
        if !newly.isEmpty { try? context.save() }
        return newly
    }
}

/// Which steps of a ladder a milestone tile shows.
public enum MilestoneWindow {
    /// How many steps a tile shows.
    public static let size = 6

    /// The last reached step first, then the next ones; all steps when there are few.
    ///
    /// Near the end of a ladder the window moves back so it stays full.
    /// - Parameters:
    ///   - count: The number of steps on the ladder.
    ///   - reached: Whether the step at an index is reached.
    ///   - size: How many steps fit.
    /// - Returns: The indices to show, in ladder order.
    public static func indices(count: Int, reached: (Int) -> Bool, size: Int = size) -> Range<Int> {
        guard count > size else { return 0..<count }
        let last = (0..<count).last(where: reached) ?? 0
        let start = min(last, count - size)
        return start..<(start + size)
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

    /// A value of a ladder, with the unit of an own milestone, such as "25 Bücher".
    public static func value(_ value: Int, ladder: MilestoneLadder) -> String {
        let unit = ladder.unit?.trimmingCharacters(in: .whitespaces) ?? ""
        let text = Self.value(value, kind: ladder.kind)
        return unit.isEmpty ? text : "\(text) \(unit)"
    }
}
