import Foundation

/// Short captions that name what an entry is linked to.
public enum LinkCaption {
    /// The caption for a linked challenge.
    public static func challenge(_ title: String) -> String {
        Strings.General.linkedToChallenge(title)
    }

    /// The caption for a linked group.
    public static func group(_ title: String) -> String {
        Strings.General.linkedToGroup(title)
    }

    /// The caption for a linked reward.
    public static func reward(_ title: String) -> String {
        Strings.General.linkedToReward(title)
    }

    /// One title uses the single-challenge caption. Several are listed together.
    public static func challenges(_ titles: [String], fallback: String? = nil) -> String? {
        let names = titles.filter { !$0.isEmpty }
        if names.count == 1 { return challenge(names[0]) }
        if names.count > 1 {
            return Strings.General.linkedToChallenges(countedTitles(names))
        }
        if let fallback, !fallback.isEmpty { return challenge(fallback) }
        return nil
    }

    /// The caption for linked calendar events, or `nil` without a title.
    public static func calendar(titles: [String], count: Int, singleDate: Date?) -> String? {
        let unique = Array(Set(titles.filter { !$0.isEmpty })).sorted()
        guard let first = unique.first else { return nil }
        if unique.count == 1, count == 1, let singleDate {
            let when = AppDate.numeric(singleDate)
            return Strings.General.linkedToCalendar(first, when)
        }
        if unique.count == 1 {
            return Strings.General.linkedToCalendar(first, count)
        }
        let names = unique.prefix(3).joined(separator: ", ")
        return Strings.General.linkedToCalendar2(names)
    }

    /// Collapses repeated titles. Twelve events named Gym become "Gym · 12".
    public static func countedTitles(_ titles: [String]) -> String {
        var counts: [String: Int] = [:]
        for title in titles where !title.isEmpty {
            counts[title, default: 0] += 1
        }
        return counts.keys.sorted().map { title in
            let count = counts[title] ?? 0
            return count > 1 ? "\(title) · \(count)" : title
        }.joined(separator: ", ")
    }
}
