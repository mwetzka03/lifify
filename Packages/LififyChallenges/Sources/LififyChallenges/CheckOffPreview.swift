import Foundation
import LififyCore
import SwiftData

/// What a tap on a challenge would do, shown before it happens: check off or take back, with the
/// coins, XP, and streak it moves. A check-off is a tap away on the board, so the app asks first.
public struct CheckOffPreview: Equatable, Sendable {
    /// Whether the tap takes an existing check-off back.
    public let isUndo: Bool
    /// The coins gained, or lost when taken back.
    public let coins: Int
    /// The XP gained, or lost when taken back.
    public let xp: Int
    /// The streak now, when the challenge keeps one.
    public let streakBefore: Int?
    /// The streak after the tap, when the challenge keeps one.
    public let streakAfter: Int?

    /// Whether the tap moves the streak.
    public var changesStreak: Bool {
        guard let streakBefore, let streakAfter else { return false }
        return streakBefore != streakAfter
    }
}

@MainActor
public extension ChallengeFinish {
    /// Works out what checking a challenge off on a day, or taking that check-off back, would bring.
    ///
    /// - Parameters:
    ///   - challenge: The tapped challenge.
    ///   - date: The day of the check-off.
    ///   - completions: All check-offs.
    ///   - transactions: The wallet, for the coins a check-off booked.
    ///   - events: The calendar events, for streak goals and coins.
    /// - Returns: The coins, XP, and streak the tap would move.
    static func preview(
        challenge: ChallengeItem,
        on date: Date,
        completions: [ChallengeCompletion],
        transactions: [CoinTransaction],
        events: [ChallengeCalendarEvent]
    ) -> CheckOffPreview {
        let own = completions.filter { $0.challengeID == challenge.id }
        let existing = own.first { Calendar.current.isDate($0.date, inSameDayAs: date) }
        let after = existing.map { done in own.filter { $0.id != done.id } }
            ?? own + [ChallengeCompletion(challengeID: challenge.id, date: date, earnedCoins: 0)]
        let streaks = StreakSettings.isEnabled(for: challenge.id)
        let streak = { (list: [ChallengeCompletion]) in
            streaks ? ChallengeService.status(for: challenge, endingOn: date, completions: list, events: events).count : nil
        }
        let coins = existing.map { done in transactions.filter { $0.referenceID == done.id }.reduce(0) { $0 + $1.amount } }
            ?? ChallengeService.projectedCoins(challenge: challenge, on: date, completions: completions, events: events)
        let index = own.filter { $0.date < (existing?.date ?? date) }.count
        return CheckOffPreview(
            isUndo: existing != nil,
            coins: abs(coins),
            xp: ExperienceRules.xp(of: challenge, index: index),
            streakBefore: streak(own),
            streakAfter: streak(after)
        )
    }

    /// Starts a check-off: books it at once, or, when a time slot finishes, returns the suggested
    /// actual minutes so the caller can ask for them first.
    ///
    /// - Returns: The minutes to ask for, or `nil` when the check-off is already booked.
    static func begin(
        challenge: ChallengeItem,
        on date: Date,
        completions: [ChallengeCompletion],
        transactions: [CoinTransaction],
        events: [ChallengeCalendarEvent],
        context: ModelContext
    ) -> Int? {
        if let minutes = suggestedMinutes(challenge: challenge, on: date, completions: completions, events: events) {
            return minutes
        }
        commit(
            challenge: challenge, date: date, actualMinutes: nil, completions: completions,
            transactions: transactions, events: events, context: context
        )
        return nil
    }
}
