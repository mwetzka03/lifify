import Foundation
import LififyCore

/// How demanding an abstinence is. Harder ones pay a larger bonus.
public enum AbstinenceDifficulty: String, CaseIterable, Identifiable, Equatable, Sendable {
    case easy
    case medium
    case hard

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .easy: Strings.Challenges.easy
        case .medium: Strings.Challenges.medium
        case .hard: Strings.Challenges.hard
        }
    }
}

/// Bonus steps. Hours are exact durations. Days and the year follow the calendar.
public enum AbstinenceMilestone: String, CaseIterable, Identifiable, Equatable {
    case hour1 = "1h"
    case hour2 = "2h"
    case hour4 = "4h"
    case hour8 = "8h"
    case hour24 = "24h"
    case hour72 = "72h"
    case day7 = "7d"
    case day14 = "14d"
    case day30 = "30d"
    case year1 = "1y"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .hour1: Strings.Challenges.n1Hour
        case .hour2: Strings.Challenges.n2Hours
        case .hour4: Strings.Challenges.n4Hours
        case .hour8: Strings.Challenges.n8Hours
        case .hour24: Strings.Challenges.n24Hours
        case .hour72: Strings.Challenges.n72Hours
        case .day7: Strings.General.n7Days
        case .day14: Strings.Challenges.n14Days
        case .day30: Strings.General.n30Days
        case .year1: Strings.Challenges.n1Year
        }
    }

    /// The moment this milestone is reached.
    public func due(from start: Date, calendar: Calendar = .current) -> Date {
        switch self {
        case .hour1: return start.addingTimeInterval(3_600)
        case .hour2: return start.addingTimeInterval(2 * 3_600)
        case .hour4: return start.addingTimeInterval(4 * 3_600)
        case .hour8: return start.addingTimeInterval(8 * 3_600)
        case .hour24: return start.addingTimeInterval(24 * 3_600)
        case .hour72: return start.addingTimeInterval(72 * 3_600)
        case .day7: return calendar.date(byAdding: .day, value: 7, to: start) ?? start
        case .day14: return calendar.date(byAdding: .day, value: 14, to: start) ?? start
        case .day30: return calendar.date(byAdding: .day, value: 30, to: start) ?? start
        case .year1: return calendar.date(byAdding: .year, value: 1, to: start) ?? start
        }
    }
}

/// An elapsed time split for display.
public struct AbstinenceClock: Equatable {
    public var days: Int
    public var hours: Int
    public var minutes: Int
    public var seconds: Int

    public init(days: Int, hours: Int, minutes: Int, seconds: Int) {
        self.days = days
        self.hours = hours
        self.minutes = minutes
        self.seconds = seconds
    }
}

/// The days and bonuses still to pay.
public struct AbstinenceAwardPlan: Equatable {
    public var days: [Date]
    public var milestones: [AbstinenceMilestone]

    public init(days: [Date], milestones: [AbstinenceMilestone]) {
        self.days = days
        self.milestones = milestones
    }
}

/// Pure timer, daily coins, and bonus steps. Nothing here reads or writes stored data.
public enum AbstinenceRules {
    public static let defaultMultipliers: [AbstinenceDifficulty: [String: Double]] = [
        .easy: [
            "1h": 0.5, "2h": 0.5, "4h": 1, "8h": 1, "24h": 2,
            "72h": 3, "7d": 4, "14d": 5, "30d": 8, "1y": 12
        ],
        .medium: [
            "1h": 2, "2h": 2, "4h": 3, "8h": 4, "24h": 6,
            "72h": 10, "7d": 14, "14d": 20, "30d": 30, "1y": 50
        ],
        .hard: [
            "1h": 4, "2h": 4, "4h": 6, "8h": 8, "24h": 12,
            "72h": 20, "7d": 28, "14d": 40, "30d": 60, "1y": 100
        ]
    ]

    /// The time since the start, never negative.
    public static func elapsed(from start: Date, to now: Date) -> TimeInterval {
        max(0, now.timeIntervalSince(start))
    }

    /// Splits a time span for the clock.
    public static func clock(_ interval: TimeInterval) -> AbstinenceClock {
        let total = max(0, Int(interval.rounded(.down)))
        return AbstinenceClock(
            days: total / 86_400,
            hours: (total % 86_400) / 3_600,
            minutes: (total % 3_600) / 60,
            seconds: total % 60
        )
    }

    /// The bonus coins of a milestone.
    public static func bonusCoins(base: Int, multiplier: Double) -> Int {
        guard base > 0, multiplier > 0 else { return 0 }
        return Int((Double(base) * multiplier).rounded())
    }

    /// Applies stored multipliers over the defaults.
    public static func merging(_ stored: [String: Double], defaults: [String: Double]) -> [String: Double] {
        var map = defaults
        for (key, value) in stored where defaults[key] != nil && value >= 0 {
            map[key] = value
        }
        return map
    }

    /// Lists the milestones reached so far.
    public static func reached(start: Date, now: Date, calendar: Calendar = .current) -> [AbstinenceMilestone] {
        guard now >= start else { return [] }
        return AbstinenceMilestone.allCases.filter { now >= $0.due(from: start, calendar: calendar) }
    }

    /// Lists the start of each full day since the start.
    public static func dayStarts(from start: Date, through now: Date, calendar: Calendar = .current) -> [Date] {
        guard now >= start else { return [] }
        let last = calendar.startOfDay(for: now)
        var cursor = calendar.startOfDay(for: start)
        var days: [Date] = []
        var guardCount = 0
        while cursor <= last && guardCount < 4_000 {
            days.append(cursor)
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
            guardCount += 1
        }
        return days
    }

    /// Days that still need the base coins, and bonus steps not yet paid for this run.
    public static func plan(
        start: Date,
        now: Date,
        completedDays: Set<Date>,
        awarded: Set<String>,
        calendar: Calendar = .current
    ) -> AbstinenceAwardPlan {
        let days = dayStarts(from: start, through: now, calendar: calendar).filter { !completedDays.contains($0) }
        let milestones = reached(start: start, now: now, calendar: calendar).filter { !awarded.contains($0.rawValue) }
        return AbstinenceAwardPlan(days: days, milestones: milestones)
    }

    /// The home card shows the last bonus already reached today.
    /// A later step on the same day stays hidden until its time has passed.
    public static func currentNotices(
        _ notices: [AbstinenceNotice],
        on day: Date,
        calendar: Calendar = .current
    ) -> [AbstinenceNotice] {
        let reached = notices.filter {
            $0.date <= day && calendar.isDate($0.date, inSameDayAs: day)
        }
        let grouped = Dictionary(grouping: reached, by: \.challengeID)
        return grouped.keys.sorted { $0.uuidString < $1.uuidString }.compactMap { id in
            grouped[id]?.max { $0.date < $1.date }
        }
    }
}

/// The identifiers of planned abstinence notices: "challenge|step|run start".
@MainActor
public enum AbstinenceNoticePlan {
    /// Says whether a notification identifier is an abstinence step notice.
    public nonisolated static func isAbstinenceNotice(_ id: String) -> Bool {
        let parts = id.split(separator: "|")
        return parts.count == 3 && UUID(uuidString: String(parts[0])) != nil
            && AbstinenceMilestone(rawValue: String(parts[1])) != nil
    }

    /// The notices that belong to the running abstinence challenges: future steps not paid yet.
    public static func ids(for challenges: [ChallengeItem], now: Date) -> Set<String> {
        var ids = Set<String>()
        for challenge in challenges where challenge.category == .abstinence && !challenge.isArchived {
            let start = challenge.startDate ?? challenge.createdAt
            let awarded = AbstinenceSettings.awarded(for: challenge.id)
            for milestone in AbstinenceMilestone.allCases where !awarded.contains(milestone.rawValue) && milestone.due(from: start) > now {
                ids.insert("\(challenge.id.uuidString)|\(milestone.rawValue)|\(start.timeIntervalSince1970)")
            }
        }
        return ids
    }
}

