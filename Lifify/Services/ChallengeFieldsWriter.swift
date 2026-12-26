import Foundation
import LififyChallenges
import LififyCore

/// Writes the plain fields of a challenge. The challenge form and the entries from Ultron both use it,
/// so a challenge is stored the same way whoever creates it.
@MainActor
enum ChallengeFieldsWriter {
    /// Writes the fields every challenge has. An abstinence challenge passes `.daily` and no end date.
    static func apply(
        to challenge: ChallengeItem,
        title: String,
        details: String,
        categoryKey: String,
        priority: ChallengePriority,
        recurrence: ChallengeRecurrence,
        startDate: Date?,
        endDate: Date?,
        weekdays: Set<Int>,
        coins: Int,
        weeklyGoal: Int?
    ) {
        challenge.title = title
        challenge.details = details
        challenge.categoryRaw = categoryKey
        challenge.priority = priority
        challenge.recurrence = recurrence
        challenge.startDate = startDate
        challenge.endDate = endDate
        challenge.weekdaySet = weekdays
        challenge.rewardCoins = max(coins, 0)
        challenge.streakTarget = 0
        WeeklyTarget.setManual(weeklyGoal, for: challenge.id)
    }
}
