import Foundation
import LififyCore
import SwiftData

/// How hard a challenge is. It suggests the coins of a check-off and sets the share of those coins
/// that counts as XP, so a challenge always pays more coins than XP.
public enum ChallengeDifficulty: String, CaseIterable, Identifiable, Sendable {
    case veryEasy
    case easy
    case medium
    case hard
    case veryHard

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .veryEasy: Strings.Challenges.veryEasy
        case .easy: Strings.Challenges.easy
        case .medium: Strings.Challenges.medium
        case .hard: Strings.Challenges.hard
        case .veryHard: Strings.Challenges.veryHard
        }
    }

    /// The coins the form suggests for this difficulty; the person may change them.
    public var suggestedCoins: Int {
        switch self {
        case .veryEasy: 5
        case .easy: 10
        case .medium: 25
        case .hard: 50
        case .veryHard: 100
        }
    }

    /// The share of the base coins a check-off pays as XP, always below one.
    public var xpFactor: Double {
        switch self {
        case .veryEasy: 0.4
        case .easy: 0.5
        case .medium: 0.6
        case .hard: 0.75
        case .veryHard: 0.9
        }
    }
}

/// The difficulty of each challenge, kept in the link table so the challenge model stays unchanged.
@MainActor
public enum ChallengeDifficultyStore {
    /// The difficulty of a challenge; medium when none was set.
    public static func difficulty(for id: UUID) -> ChallengeDifficulty {
        LinkTable.map(.challengeDifficulty)[id.uuidString].flatMap(ChallengeDifficulty.init(rawValue:)) ?? .medium
    }

    /// Stores a difficulty.
    public static func set(_ difficulty: ChallengeDifficulty, for id: UUID) {
        LinkTable.set(.challengeDifficulty, key: id.uuidString, value: difficulty.rawValue)
    }
}

/// How much experience (XP) a check-off is worth.
///
/// A check-off pays its base coins times the difficulty's XP factor. Each further check-off of a
/// recurring challenge pays 2 % less, down to 30 %, while its coins keep rising with the streak.
/// XP are counted from all check-offs, so a change of coins or difficulty applies to the past too.
@MainActor
public enum ExperienceRules {
    /// XP of one clean day of an abstinence challenge.
    public static let abstinenceDayXP = 10
    /// How much less each further check-off of a recurring challenge pays.
    public nonisolated static let decayPerCheck = 0.02
    /// The lowest share a recurring challenge keeps.
    public nonisolated static let decayFloor = 0.3

    /// The share of XP the check-off with this index (0 = first) keeps.
    public nonisolated static func decay(index: Int, recurring: Bool) -> Double {
        guard recurring else { return 1 }
        return max(decayFloor, 1 - decayPerCheck * Double(max(index, 0)))
    }

    /// The XP of the check-off with an index, before a weekly bonus.
    ///
    /// - Parameters:
    ///   - challenge: The challenge.
    ///   - index: How many check-offs of it came before.
    /// - Returns: The XP, at least one when the challenge pays coins.
    public static func xp(of challenge: ChallengeItem, index: Int) -> Int {
        if challenge.category == .abstinence { return abstinenceDayXP }
        return xp(
            coins: challenge.rewardCoins,
            difficulty: ChallengeDifficultyStore.difficulty(for: challenge.id),
            index: index,
            recurring: challenge.recurrence != .none
        )
    }

    /// The XP of base coins at a difficulty for the check-off with an index.
    public nonisolated static func xp(coins: Int, difficulty: ChallengeDifficulty, index: Int, recurring: Bool) -> Int {
        guard coins > 0 else { return 0 }
        let value = Double(coins) * difficulty.xpFactor * decay(index: index, recurring: recurring)
        return max(1, Int(value.rounded()))
    }

    /// The XP one past check-off paid: its place among the challenge's check-offs sets the fall
    /// for repeats, and its week's pick doubles it, the same as the total counts it.
    ///
    /// - Parameters:
    ///   - challenge: The challenge that was checked off.
    ///   - date: The day of the check-off.
    ///   - completions: The challenge's check-offs; others are ignored.
    /// - Returns: The XP of that check-off, or 0 when there is none that day.
    public static func paidXP(of challenge: ChallengeItem, on date: Date, completions: [ChallengeCompletion]) -> Int {
        let own = completions.filter { $0.challengeID == challenge.id }.sorted { $0.date < $1.date }
        guard let index = own.firstIndex(where: { Calendar.current.isDate($0.date, inSameDayAs: date) }),
              !isForfeited(own[index], of: challenge) else { return 0 }
        let doubled = WeeklyBonus.picks(on: own[index].date).contains(challenge.id)
        return xp(of: challenge, index: index) * (doubled ? 2 : 1)
    }

    /// The XP the next check-off pays, doubled when the challenge is a weekly pick.
    public static func nextXP(of challenge: ChallengeItem, completions: [ChallengeCompletion], now: Date = AppClock.now) -> Int {
        let count = completions.filter { $0.challengeID == challenge.id }.count
        let doubled = WeeklyBonus.picks(on: now).contains(challenge.id)
        return xp(of: challenge, index: count) * (doubled ? 2 : 1)
    }

    /// The base XP of reaching a bonus step of an abstinence run, before its difficulty: half its
    /// coins, rounded half up. Abstinence pays mostly coins, like a challenge, while its steps still
    /// bring far more XP than a single check-off.
    public static func abstinenceStepXP(_ milestone: AbstinenceMilestone) -> Int {
        max(1, Int((Double(MilestoneBonus.abstinenceBaseCoins(milestone)) / 2).rounded(.toNearestOrAwayFromZero)))
    }

    /// All XP earned so far: check-offs, abstinence steps of every run, and milestone steps.
    ///
    /// - Parameters:
    ///   - challenges: All challenges.
    ///   - completions: All check-offs.
    ///   - now: The current time, for the running abstinence runs.
    /// - Returns: The total XP.
    public static func total(challenges: [ChallengeItem], completions: [ChallengeCompletion], now: Date = AppClock.now) -> Int {
        ExperienceTimeline.events(challenges: challenges, completions: completions, now: now).reduce(0) { $0 + $1.xp }
    }

    /// Whether a clean day belongs to an abstinence run that ended in a relapse, so it pays no XP.
    public static func isForfeited(_ completion: ChallengeCompletion, of challenge: ChallengeItem, calendar: Calendar = .current) -> Bool {
        guard challenge.category == .abstinence else { return false }
        return completion.date < calendar.startOfDay(for: challenge.startDate ?? challenge.createdAt)
    }
}

/// A rank, reached at a level, ordered by worth from Bronze to Legend. Every rank but Legend has the
/// tiers IV (lowest) to I across its levels, as in ranked games.
public enum ExperienceRank: Int, CaseIterable, Identifiable, Sendable {
    case bronze = 1
    case silver = 5
    case gold = 10
    case platinum = 25
    case emerald = 50
    case sapphire = 75
    case ruby = 100
    case diamond = 125
    case legend = 200

    public var id: Int { rawValue }
    /// The level that reaches the rank.
    public var level: Int { rawValue }

    public var title: String {
        switch self {
        case .bronze: Strings.Challenges.bronze
        case .silver: Strings.Challenges.silver
        case .gold: Strings.Challenges.gold
        case .platinum: Strings.Challenges.platinum
        case .emerald: Strings.Challenges.emerald
        case .sapphire: Strings.Challenges.sapphire
        case .ruby: Strings.Challenges.ruby
        case .diamond: Strings.Challenges.diamond
        case .legend: Strings.Challenges.legend
        }
    }

    public var symbol: String {
        switch self {
        case .bronze: "medal.fill"
        case .silver: "rosette"
        case .gold: "trophy.fill"
        case .platinum: "shield.checkered"
        case .emerald: "hexagon.fill"
        case .sapphire: "seal.fill"
        case .ruby: "suit.diamond.fill"
        case .diamond: "diamond.fill"
        case .legend: "crown.fill"
        }
    }

    /// The rank's own color as red, green, and blue from 0 to 1.
    public var rgb: (red: Double, green: Double, blue: Double) {
        switch self {
        case .bronze: (0.72, 0.45, 0.2)
        case .silver: (0.6, 0.63, 0.68)
        case .gold: (0.9, 0.7, 0.1)
        case .platinum: (0.45, 0.7, 0.75)
        case .emerald: (0.1, 0.65, 0.4)
        case .sapphire: (0.15, 0.35, 0.8)
        case .ruby: (0.8, 0.1, 0.25)
        case .diamond: (0.35, 0.75, 0.95)
        case .legend: (0.6, 0.3, 0.85)
        }
    }

    /// The coins paid on reaching the rank, on top of the level coins.
    public var bonusCoins: Int {
        switch self {
        case .bronze: 0
        case .silver: 40
        case .gold: 100
        case .platinum: 200
        case .emerald: 400
        case .sapphire: 600
        case .ruby: 1_000
        case .diamond: 1_400
        case .legend: 2_000
        }
    }

    /// The rank of a level.
    public static func of(level: Int) -> ExperienceRank {
        allCases.last { $0.level <= level } ?? .bronze
    }

    /// The next rank after a level, if there is one.
    public static func next(after level: Int) -> ExperienceRank? {
        allCases.first { $0.level > level }
    }

    /// The tier of a level inside its rank, 4 (IV, lowest) to 1 (I), or `nil` for Legend.
    ///
    /// The rank's levels split into four even parts; Platinum (25–49) is IV 25–31, III 32–37,
    /// II 38–43, and I 44–49.
    public static func tier(of level: Int) -> Int? {
        let rank = of(level: level)
        guard let next = next(after: level) else { return nil }
        let span = next.level - rank.level
        return 4 - min((level - rank.level) * 4 / span, 3)
    }

    /// The rank with its tier, such as "Gold II".
    public static func label(level: Int) -> String {
        let rank = of(level: level)
        guard let tier = tier(of: level) else { return rank.title }
        return "\(rank.title) \(["I", "II", "III", "IV"][tier - 1])"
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
    /// The rank with its tier, such as "Gold II".
    public var rankLabel: String { ExperienceRank.label(level: level) }
    /// The share of the current level done, from 0 to 1.
    public var fraction: Double { xpForLevel > 0 ? Double(xpIntoLevel) / Double(xpForLevel) : 0 }
}

/// The level curve: the first levels come after a few check-offs, later ones take longer.
public enum LevelRules {
    /// One stretch of the level curve: from its first level on, the XP grow with this exponent.
    public struct CurveSegment: Equatable, Sendable {
        /// The level where the stretch starts; its threshold is the end of the stretch before.
        public let fromLevel: Int
        /// The exponent of (level − 1) inside the stretch.
        public let exponent: Double
    }

    /// The stretches of the curve: 1.6 up to level 50, then steeper every 50 levels, so the late
    /// levels take clearly longer. The first stretch must start at level 1.
    public static let segments: [CurveSegment] = [
        CurveSegment(fromLevel: 1, exponent: 1.6),
        CurveSegment(fromLevel: 50, exponent: 1.7),
        CurveSegment(fromLevel: 100, exponent: 1.8),
        CurveSegment(fromLevel: 150, exponent: 1.9),
    ]

    /// The total XP that reaches a level. Up to level 50 it is 20 × (level − 1)^1.6; each later
    /// stretch starts at the threshold of its first level and adds 20 × ((level − 1)^e − (start − 1)^e)
    /// with its own exponent e, so the curve has no jump and every level costs more than the one
    /// before. Examples: level 2 needs 20 XP, level 10 673, level 25 3,231, level 50 10,124,
    /// level 75 25,294, level 100 44,570, level 150 129,593, level 200 326,887.
    public static func xpToReach(_ level: Int) -> Int {
        guard level > 1, let segment = segments.last(where: { $0.fromLevel < level }) else { return 0 }
        let start = segment.fromLevel
        let grown = pow(Double(level - 1), segment.exponent) - pow(Double(start - 1), segment.exponent)
        return xpToReach(start) + Int((20 * grown).rounded())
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

    /// The coins of reaching a level: two per level, plus a rank's bonus. The owner found the earlier
    /// five per level and rank bonuses too generous, so both are 40 % of them.
    public static func coins(for level: Int) -> Int {
        let rank = ExperienceRank.allCases.first { $0.level == level }
        return 2 * level + (rank?.bonusCoins ?? 0)
    }
}

/// Keeps the level coins in the wallet equal to the levels reached. Levels earned before this feature
/// existed pay nothing, so the first start does not flood the wallet; above that floor every reached
/// level has exactly one booking at today's amount. Because XP are derived, the level can drop (a
/// changed difficulty or reward table); the bookings of levels no longer reached then go, and they
/// pay again when the level is reached again.
@MainActor
public enum LevelRewards {
    /// Brings the level bookings in line with the current level and amounts.
    ///
    /// - Parameters:
    ///   - progress: The current level.
    ///   - context: The database context.
    ///   - now: The date of new bookings.
    /// - Returns: The levels newly paid, to announce them.
    @discardableResult
    public static func settle(_ progress: LevelProgress, context: ModelContext, now: Date = AppClock.now) -> [Int] {
        let bookings = levelBookings(context: context)
        let floor = floor(current: progress.level, booked: bookings.keys)
        var paid: [Int] = []
        for (level, booking) in bookings where level <= floor || level > progress.level {
            context.delete(booking)
        }
        if progress.level > floor {
            for level in (floor + 1)...progress.level {
                let amount = LevelRules.coins(for: level)
                if let booking = bookings[level] {
                    if booking.amount != amount { booking.amount = amount }
                } else {
                    context.insert(CoinTransaction(date: now, title: title(for: level), amount: amount))
                    paid.append(level)
                }
            }
        }
        LinkTable.set(.levelRewarded, key: "level", value: String(progress.level))
        try? context.save()
        return paid
    }

    /// The booking title of a level; a rank level names its rank.
    static func title(for level: Int) -> String {
        let rank = ExperienceRank.allCases.first { $0.level == level }
        return rank.map { Strings.Challenges.rankLevel($0.title, level) }
            ?? Strings.Challenges.reachedLevel(level)
    }

    /// The highest level that pays nothing. It is stored on the first check: the level then, or for
    /// stores from before it was kept, one below the lowest level already booked.
    private static func floor(current: Int, booked: Dictionary<Int, CoinTransaction>.Keys) -> Int {
        if let stored = LinkTable.map(.levelRewarded)["floor"].flatMap(Int.init) { return stored }
        let value = booked.min().map { $0 - 1 } ?? current
        LinkTable.set(.levelRewarded, key: "floor", value: String(value))
        return value
    }

    /// The level bookings by level, read from their titles in either language. A second booking of
    /// the same level is removed, so each level pays once.
    private static func levelBookings(context: ModelContext) -> [Int: CoinTransaction] {
        let all = (try? context.fetch(FetchDescriptor<CoinTransaction>(predicate: #Predicate { $0.referenceID == nil }))) ?? []
        var byLevel: [Int: CoinTransaction] = [:]
        for booking in all {
            guard let level = level(inTitle: booking.title) else { continue }
            if byLevel[level] == nil { byLevel[level] = booking } else { context.delete(booking) }
        }
        return byLevel
    }

    /// The level a booking title names: "Level 12 erreicht", "Reached level 12", "Rang Gold · Level 25".
    public static func level(inTitle title: String) -> Int? {
        let isLevel = (title.hasPrefix("Level ") && title.hasSuffix(" erreicht"))
            || title.hasPrefix("Reached level ")
            || ((title.hasPrefix("Rang ") || title.hasPrefix("Rank ")) && title.lowercased().contains("· level "))
        guard isLevel else { return nil }
        let digits = title.split(whereSeparator: { !$0.isNumber }).last
        return digits.flatMap { Int($0) }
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
        if let rank = ExperienceRank.allCases.first(where: { $0.level == level }), rank != .bronze {
            return (
                Strings.Challenges.newRank(rank.title),
                Strings.Challenges.levelCrackedCoinsAndTheRank(level, coins)
            )
        }
        let title = NoticeVoice.pick([
            Strings.Challenges.level(level),
            Strings.Challenges.levelUp2(level),
            Strings.Challenges.boomLevel(level)
        ], seed: "level-\(level)")
        return (title, Strings.Challenges.coinsLandInYourWalletWho(coins))
    }

    /// Title and text for a milestone step reached; a step with a badge names it.
    public static func milestone(_ ladder: MilestoneLadder, step: Int) -> (title: String, body: String) {
        let reward = MilestoneRules.reward(ladder, step: step)
        if let badge = MilestoneBadges.badge(kind: ladder.kind, threshold: step) {
            return (
                "\(MilestoneBadges.familyTitle(of: ladder.kind)): \(badge.name) 🏅",
                Strings.Challenges.xpCoinsStraightIntoTheTrophy(badge.detail, reward.xp, reward.coins)
            )
        }
        return (
            Strings.Challenges.milestoneCracked(ladder.title),
            Strings.Challenges.reachedXpCoinsTheNextStep(MilestoneFormat.value(step, ladder: ladder), reward.xp, reward.coins)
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
