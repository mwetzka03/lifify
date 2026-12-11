import Foundation
import LififyCore

/// One XP payment with its day: a check-off, a reached abstinence step, or a reached milestone step.
public struct ExperienceEvent: Equatable, Sendable {
    /// Where the XP came from.
    public enum Source: String, Sendable {
        case challenge
        case abstinence
        case milestone
    }

    public let date: Date
    public let title: String
    public let source: Source
    public let xp: Int

    public init(date: Date, title: String, source: Source, xp: Int) {
        self.date = date
        self.title = title
        self.source = source
        self.xp = xp
    }
}

/// What earned XP within one level, merged by title, such as "Rauchfrei ×12 · 120 XP".
public struct LevelHistoryItem: Equatable, Identifiable, Sendable {
    public var id: String { "\(source.rawValue)|\(title)" }
    public let title: String
    public let source: ExperienceEvent.Source
    public let count: Int
    public let xp: Int

    public init(title: String, source: ExperienceEvent.Source, count: Int, xp: Int) {
        self.title = title
        self.source = source
        self.count = count
        self.xp = xp
    }
}

/// One level of the rank-up list: its XP threshold, when it was reached, and what earned XP in it.
public struct LevelHistoryEntry: Equatable, Identifiable, Sendable {
    public var id: Int { level }
    public let level: Int
    /// The total XP that reaches the level.
    public let threshold: Int
    /// The day the level was reached; nil for level 1 and for levels not yet reached.
    public let reachedAt: Date?
    public let isReached: Bool
    /// What earned XP while this was the current level, the most XP first.
    public let items: [LevelHistoryItem]
}

/// Lists every XP payment in order and builds the rank-up list from it. The total XP is the sum of
/// these events, so the level card and the list never disagree.
@MainActor
public enum ExperienceTimeline {
    /// All XP payments, oldest first.
    ///
    /// - Parameters:
    ///   - challenges: All challenges.
    ///   - completions: All check-offs.
    ///   - now: The current time, for the running abstinence runs.
    /// - Returns: The events in the order they were earned.
    public static func events(challenges: [ChallengeItem], completions: [ChallengeCompletion], now: Date = AppClock.now) -> [ExperienceEvent] {
        let all = checkOffEvents(challenges: challenges, completions: completions)
            + abstinenceStepEvents(challenges: challenges, now: now)
            + milestoneStepEvents()
        return all.enumerated()
            .sorted { ($0.element.date, $0.offset) < ($1.element.date, $1.offset) }
            .map(\.element)
    }

    /// The XP of every check-off, with repeats falling off and weekly picks doubled.
    static func checkOffEvents(challenges: [ChallengeItem], completions: [ChallengeCompletion]) -> [ExperienceEvent] {
        let byID = Dictionary(challenges.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let bonus = WeeklyBonus.allPicks()
        var seen: [UUID: Int] = [:]
        return completions.sorted { $0.date < $1.date }.compactMap { completion in
            guard let challenge = byID[completion.challengeID],
                  !ExperienceRules.isForfeited(completion, of: challenge) else { return nil }
            let index = seen[challenge.id, default: 0]
            seen[challenge.id] = index + 1
            let doubled = bonus[WeeklyBonus.weekKey(completion.date)]?.contains(completion.challengeID) == true
            let xp = ExperienceRules.xp(of: challenge, index: index) * (doubled ? 2 : 1)
            let source: ExperienceEvent.Source = challenge.category == .abstinence ? .abstinence : .challenge
            return ExperienceEvent(date: completion.date, title: challenge.title, source: source, xp: xp)
        }
    }

    /// The step XP of each abstinence challenge's running run, dated when the step was due.
    static func abstinenceStepEvents(challenges: [ChallengeItem], now: Date) -> [ExperienceEvent] {
        challenges.filter { $0.category == .abstinence }.flatMap { challenge in
            let start = challenge.startDate ?? challenge.createdAt
            let difficulty = AbstinenceSettings.difficulty(for: challenge.id)
            return AbstinenceRules.reached(start: start, now: now).map { step in
                ExperienceEvent(
                    date: step.due(from: start),
                    title: "\(challenge.title) · \(step.label)",
                    source: .abstinence,
                    xp: MilestoneBonus.scaled(ExperienceRules.abstinenceStepXP(step), difficulty)
                )
            }
        }
    }

    /// The XP of every reached step that still belongs to a ladder, every period of refreshing ones.
    static func milestoneStepEvents() -> [ExperienceEvent] {
        MilestoneStore.all().flatMap { ladder in
            MilestoneStore.reachedEntries(ladder).compactMap { entry -> ExperienceEvent? in
                guard ladder.index(of: entry.step) != nil else { return nil }
                return ExperienceEvent(
                    date: entry.date,
                    title: "\(ladder.title) · \(MilestoneFormat.value(entry.step, ladder: ladder))",
                    source: .milestone,
                    xp: MilestoneRules.reward(ladder, step: entry.step).xp
                )
            }
        }
    }

    /// Builds the rank-up list: every level from 1 up to the last that matters, with its threshold,
    /// the day it was reached, and what earned XP while it was the current level.
    ///
    /// - Parameters:
    ///   - events: The XP payments, oldest first.
    ///   - through: The highest level to list; levels above the current one are shown as goals.
    /// - Returns: The levels, the lowest first.
    public nonisolated static func levels(events: [ExperienceEvent], through: Int) -> [LevelHistoryEntry] {
        var reachedAt: [Int: Date] = [:]
        var grouped: [Int: [ExperienceEvent]] = [:]
        var total = 0
        for event in events where event.xp > 0 {
            let before = LevelRules.progress(totalXP: total).level
            grouped[before, default: []].append(event)
            total += event.xp
            let after = LevelRules.progress(totalXP: total).level
            if after > before {
                for level in (before + 1)...after { reachedAt[level] = event.date }
            }
        }
        let current = LevelRules.progress(totalXP: total).level
        return (1...max(through, current)).map { level in
            LevelHistoryEntry(
                level: level,
                threshold: LevelRules.xpToReach(level),
                reachedAt: reachedAt[level],
                isReached: level <= current,
                items: merged(grouped[level] ?? [])
            )
        }
    }

    /// Merges the events of one level by title and source, the most XP first.
    nonisolated static func merged(_ events: [ExperienceEvent]) -> [LevelHistoryItem] {
        var sums: [String: (title: String, source: ExperienceEvent.Source, count: Int, xp: Int)] = [:]
        for event in events {
            let key = "\(event.source.rawValue)|\(event.title)"
            let old = sums[key] ?? (event.title, event.source, 0, 0)
            sums[key] = (old.title, old.source, old.count + 1, old.xp + event.xp)
        }
        return sums.values
            .map { LevelHistoryItem(title: $0.title, source: $0.source, count: $0.count, xp: $0.xp) }
            .sorted { ($0.xp, $1.title) > ($1.xp, $0.title) }
    }
}
