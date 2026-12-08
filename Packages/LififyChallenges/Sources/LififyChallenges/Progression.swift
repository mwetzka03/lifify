import Foundation
import LififyCore
import SwiftData

/// How much experience (XP) a check-off is worth, from the effort the challenge already describes.
///
/// Nothing is entered by hand: the planned minutes decide, or else the category; the streak bonus of
/// the coins applies on top. XP never go down, unlike coins, which are spent.
@MainActor
public enum ExperienceRules {
    /// XP of one day of a steps or calorie challenge.
    public static let automaticXP = 15
    /// XP of one clean day of an abstinence challenge.
    public static let abstinenceDayXP = 10

    /// The XP of one check-off before the streak bonus.
    public static func effort(of challenge: ChallengeItem) -> Int {
        if ChallengeCheckoff.isAutomatic(challenge.externalIdentifier) { return automaticXP }
        if challenge.category == .abstinence { return abstinenceDayXP }
        if let minutes = ChallengeTimeStore.minutes(for: challenge.id), minutes > 0 {
            return min(max(minutes, 10), 120)
        }
        return categoryXP(challenge.category)
    }

    /// The XP of a category without planned minutes.
    public static func categoryXP(_ category: ChallengeCategory) -> Int {
        switch category {
        case .sport: 40
        case .health: 25
        case .todo: 20
        case .habit, .other: 15
        case .abstinence: abstinenceDayXP
        }
    }

    /// The XP of one check-off: effort times the streak bonus the coins of that day show.
    ///
    /// - Parameters:
    ///   - completion: The check-off.
    ///   - challenge: Its challenge.
    /// - Returns: The XP; the bonus is read from paid coins over base coins, between 1 and 3.
    public static func xp(for completion: ChallengeCompletion, challenge: ChallengeItem) -> Int {
        let base = Double(effort(of: challenge))
        guard challenge.rewardCoins > 0, completion.earnedCoins > 0 else { return Int(base) }
        let bonus = min(max(Double(completion.earnedCoins) / Double(challenge.rewardCoins), 1), 3)
        return Int((base * bonus).rounded())
    }

    /// The base XP of reaching a bonus step of an abstinence run, before its difficulty: the same as
    /// its coins, because abstinence rewards both evenly.
    public static func abstinenceStepXP(_ milestone: AbstinenceMilestone) -> Int {
        MilestoneBonus.abstinenceBaseCoins(milestone)
    }

    /// All XP earned so far: check-offs, abstinence steps of every run, and milestone steps.
    ///
    /// - Parameters:
    ///   - challenges: All challenges.
    ///   - completions: All check-offs.
    ///   - now: The current time, for the running abstinence runs.
    /// - Returns: The total XP.
    public static func total(challenges: [ChallengeItem], completions: [ChallengeCompletion], now: Date = AppClock.now) -> Int {
        let byID = Dictionary(challenges.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let bonus = WeeklyBonus.allPicks()
        let checks = completions.reduce(0) { sum, completion in
            guard let challenge = byID[completion.challengeID] else { return sum }
            let doubled = bonus[WeeklyBonus.weekKey(completion.date)]?.contains(completion.challengeID) == true
            return sum + xp(for: completion, challenge: challenge) * (doubled ? 2 : 1)
        }
        let abstinence = challenges.filter { $0.category == .abstinence }.reduce(0) { $0 + abstinenceXP(of: $1, now: now) }
        return checks + abstinence + MilestoneStore.earnedXP()
    }

    /// The step XP of an abstinence challenge over its finished runs and the running one.
    static func abstinenceXP(of challenge: ChallengeItem, now: Date) -> Int {
        let finished = AbstinenceSettings.relapses(for: challenge.id).map { relapse in
            AbstinenceRules.reached(start: relapse.date.addingTimeInterval(-relapse.lasted), now: relapse.date)
        }
        let running = AbstinenceRules.reached(start: challenge.startDate ?? challenge.createdAt, now: now)
        let difficulty = AbstinenceSettings.difficulty(for: challenge.id)
        return (finished + [running]).joined().reduce(0) { $0 + MilestoneBonus.scaled(abstinenceStepXP($1), difficulty) }
    }
}

/// A rank, reached at a level: Neuling at 1, then 5, 10, 25, 50, 100, and 200.
public enum ExperienceRank: Int, CaseIterable, Identifiable, Sendable {
    case newcomer = 1
    case starter = 5
    case advanced = 10
    case pro = 25
    case expert = 50
    case master = 100
    case legend = 200

    public var id: Int { rawValue }
    /// The level that reaches the rank.
    public var level: Int { rawValue }

    public var title: String {
        switch self {
        case .newcomer: L("Neuling", "Newcomer")
        case .starter: L("Einsteiger", "Starter")
        case .advanced: L("Fortgeschritten", "Advanced")
        case .pro: L("Profi", "Pro")
        case .expert: L("Experte", "Expert")
        case .master: L("Meister", "Master")
        case .legend: L("Legende", "Legend")
        }
    }

    public var symbol: String {
        switch self {
        case .newcomer: "leaf.fill"
        case .starter: "star.fill"
        case .advanced: "bolt.shield.fill"
        case .pro: "medal.fill"
        case .expert: "trophy.fill"
        case .master: "crown.fill"
        case .legend: "sparkles"
        }
    }

    /// The coins paid on reaching the rank, on top of the level coins.
    public var bonusCoins: Int {
        switch self {
        case .newcomer: 0
        case .starter: 100
        case .advanced: 250
        case .pro: 500
        case .expert: 1_000
        case .master: 2_500
        case .legend: 5_000
        }
    }

    /// The rank of a level.
    public static func of(level: Int) -> ExperienceRank {
        allCases.last { $0.level <= level } ?? .newcomer
    }

    /// The next rank after a level, if there is one.
    public static func next(after level: Int) -> ExperienceRank? {
        allCases.first { $0.level > level }
    }
}

/// Where a total of XP stands: level, rank, and the way to the next level.
public struct LevelProgress: Equatable, Sendable {
    public let totalXP: Int
    public let level: Int
    /// XP gathered inside the current level.
    public let xpIntoLevel: Int
    /// XP the current level needs in all.
    public let xpForLevel: Int

    public var rank: ExperienceRank { .of(level: level) }
    /// The share of the current level done, from 0 to 1.
    public var fraction: Double { xpForLevel > 0 ? Double(xpIntoLevel) / Double(xpForLevel) : 0 }
}

/// The level curve: the first levels come after a few check-offs, later ones take longer.
public enum LevelRules {
    /// The total XP that reaches a level: 20 × (level − 1)^1.6, so level 2 needs 20 XP, level 5
    /// about 180, level 10 about 680, level 25 about 3,200, level 50 about 10,100, level 100 about 31,500.
    public static func xpToReach(_ level: Int) -> Int {
        guard level > 1 else { return 0 }
        return Int((20 * pow(Double(level - 1), 1.6)).rounded())
    }

    /// The level and progress of a total.
    public static func progress(totalXP: Int) -> LevelProgress {
        var level = 1
        while level < 999, xpToReach(level + 1) <= totalXP { level += 1 }
        let floor = xpToReach(level)
        return LevelProgress(
            totalXP: totalXP,
            level: level,
            xpIntoLevel: totalXP - floor,
            xpForLevel: xpToReach(level + 1) - floor
        )
    }

    /// The coins of reaching a level: five per level, plus a rank's bonus.
    public static func coins(for level: Int) -> Int {
        let rank = ExperienceRank.allCases.first { $0.level == level }
        return 5 * level + (rank?.bonusCoins ?? 0)
    }
}

/// Pays the coins of new levels once. Levels earned before this feature existed pay nothing, so
/// the first start does not flood the wallet.
@MainActor
public enum LevelRewards {
    /// Books a coin transaction for every level above the last paid one.
    ///
    /// - Parameters:
    ///   - progress: The current level.
    ///   - context: The database context.
    /// - Returns: The levels that were paid.
    @discardableResult
    public static func settle(_ progress: LevelProgress, context: ModelContext, now: Date = AppClock.now) -> [Int] {
        let stored = LinkTable.map(.levelRewarded)["level"].flatMap(Int.init)
        guard let paid = stored else {
            LinkTable.set(.levelRewarded, key: "level", value: String(progress.level))
            return []
        }
        guard progress.level > paid else { return [] }
        let levels = Array((paid + 1)...progress.level)
        for level in levels {
            let rank = ExperienceRank.allCases.first { $0.level == level }
            let title = rank.map { L("Rang \($0.title) · Level \(level)", "Rank \($0.title) · level \(level)") }
                ?? L("Level \(level) erreicht", "Reached level \(level)")
            context.insert(CoinTransaction(date: now, title: title, amount: LevelRules.coins(for: level)))
        }
        LinkTable.set(.levelRewarded, key: "level", value: String(progress.level))
        try? context.save()
        return levels
    }
}

/// The texts of the notices for a new level, a new rank, and a reached milestone step.
@MainActor
public enum ProgressionNotices {
    /// The route a tap on such a notice opens: the Achievements tab.
    public static let route = "achievements"

    /// Title and text for reaching a level; a rank level gets its own words.
    public static func level(_ level: Int) -> (title: String, body: String) {
        let coins = LevelRules.coins(for: level)
        if let rank = ExperienceRank.allCases.first(where: { $0.level == level }), rank != .newcomer {
            return (
                L("Neuer Rang: \(rank.title)", "New rank: \(rank.title)"),
                L("Level \(level) erreicht. +\(coins) Coins.", "Reached level \(level). +\(coins) coins.")
            )
        }
        return (L("Level \(level)", "Level \(level)"), L("Weiter so! +\(coins) Coins.", "Keep going! +\(coins) coins."))
    }

    /// Title and text for a milestone step reached.
    public static func milestone(_ ladder: MilestoneLadder, step: Int) -> (title: String, body: String) {
        let reward = MilestoneRules.reward(ladder, step: step)
        return (
            L("Meilenstein: \(ladder.title)", "Milestone: \(ladder.title)"),
            L("\(MilestoneFormat.value(step, ladder: ladder)) erreicht. +\(reward.xp) XP, +\(reward.coins) Coins.",
              "Reached \(MilestoneFormat.value(step, ladder: ladder)). +\(reward.xp) XP, +\(reward.coins) coins.")
        )
    }
}

/// Each week a tenth of the challenges, rounded and at least one, earns double XP.
///
/// The pick is stored per week when the week is first seen, so XP of past weeks never change when
/// challenges come or go.
@MainActor
public enum WeeklyBonus {
    /// How many challenges a week doubles: a tenth, rounded half up, at least one when there are any.
    public nonisolated static func count(forChallenges total: Int) -> Int {
        guard total > 0 else { return 0 }
        return max(1, Int((Double(total) * 0.1).rounded(.toNearestOrAwayFromZero)))
    }

    /// The key of a date's week, such as "2026-W50".
    public nonisolated static func weekKey(_ date: Date, calendar: Calendar = .current) -> String {
        var iso = Calendar(identifier: .iso8601)
        iso.timeZone = calendar.timeZone
        let parts = iso.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return String(format: "%04d-W%02d", parts.yearForWeekOfYear ?? 0, parts.weekOfYear ?? 0)
    }

    /// The challenges that can be picked: open ones that are checked by hand.
    public static func candidates(_ challenges: [ChallengeItem]) -> [ChallengeItem] {
        challenges.filter {
            !$0.isArchived && $0.category != .abstinence && !ChallengeCheckoff.isAutomatic($0.externalIdentifier)
        }
    }

    /// The picks of every week seen so far.
    public static func allPicks() -> [String: Set<UUID>] {
        LinkTable.map(.weeklyBonus).mapValues { Set($0.split(separator: ",").compactMap { UUID(uuidString: String($0)) }) }
    }

    /// The picks of this week, chosen now when the week is new.
    @discardableResult
    public static func ensure(challenges: [ChallengeItem], now: Date = AppClock.now) -> Set<UUID> {
        let key = weekKey(now)
        if let stored = allPicks()[key] { return stored }
        let pool = candidates(challenges)
        let picked = Set(pool.shuffled().prefix(count(forChallenges: pool.count)).map(\.id))
        guard !picked.isEmpty else { return [] }
        LinkTable.set(.weeklyBonus, key: key, value: picked.map(\.uuidString).sorted().joined(separator: ","))
        return picked
    }

    /// The picks of the week of a date.
    public static func picks(on date: Date = AppClock.now) -> Set<UUID> {
        allPicks()[weekKey(date)] ?? []
    }
}
