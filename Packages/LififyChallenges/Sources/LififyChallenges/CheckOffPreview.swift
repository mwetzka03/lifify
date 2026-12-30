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

/// Whether a day can take a new check-off of a challenge, for the day choice in the check-off card.
public enum CheckOffDayChoice: Equatable, Sendable {
    /// The day is free: a check-off books there.
    case free
    /// The challenge is already checked off on that day; the card does not take it back from there.
    case alreadyDone
    /// A one-time challenge that is already done on another day; a second day would pay twice.
    case oneTimeDoneOn(Date)
}

@MainActor
public extension ChallengeFinish {
    /// Says whether a new check-off may go on a day: any day is allowed, but never a second check-off
    /// on the same day, and never a second one for a one-time challenge.
    ///
    /// - Parameters:
    ///   - challenge: The challenge to check off.
    ///   - date: The chosen day.
    ///   - completions: All check-offs.
    /// - Returns: Whether the day is free, or why it is not.
    static func dayChoice(challenge: ChallengeItem, on date: Date, completions: [ChallengeCompletion]) -> CheckOffDayChoice {
        let own = completions.filter { $0.challengeID == challenge.id }
        if own.contains(where: { Calendar.current.isDate($0.date, inSameDayAs: date) }) { return .alreadyDone }
        if challenge.recurrence == .none, let first = own.min(by: { $0.date < $1.date }) { return .oneTimeDoneOn(first.date) }
        return .free
    }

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
