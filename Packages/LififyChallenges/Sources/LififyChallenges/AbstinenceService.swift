import Foundation
import LififyCore
import SwiftData

/// Pays the daily base coins and each reached bonus once for the current run.
@MainActor
public enum AbstinenceService {
    /// Pays all open days and reached bonuses of the abstinence challenges.
    ///
    /// - Parameters:
    ///   - context: The database context.
    ///   - now: The time to settle up to, which may be simulated.
    public static func settle(context: ModelContext, now: Date = AppClock.now) {
        let challenges = (try? context.fetch(FetchDescriptor<ChallengeItem>())) ?? []
        let completions = (try? context.fetch(FetchDescriptor<ChallengeCompletion>())) ?? []
        let calendar = Calendar.current
        var changed = false
        for challenge in challenges where challenge.category == .abstinence && !challenge.isArchived {
            let start = challenge.startDate ?? challenge.createdAt
            let completed = Set(
                completions
                    .filter { $0.challengeID == challenge.id }
                    .map { calendar.startOfDay(for: $0.date) }
            )
            let plan = AbstinenceRules.plan(
                start: start,
                now: now,
                completedDays: completed,
                awarded: AbstinenceSettings.awarded(for: challenge.id),
                calendar: calendar
            )
            let base = AbstinenceRewards.dailyCoins(challenge.rewardCoins)
            for day in plan.days {
                let completion = ChallengeCompletion(challengeID: challenge.id, date: day, earnedCoins: base)
                SimulatedDayLedger.insert(completion, in: context)
                if base > 0 {
                    SimulatedDayLedger.book(
                        CoinTransaction(date: day, title: challenge.title, amount: base, referenceID: completion.id),
                        in: context
                    )
                }
                changed = true
            }
            if !plan.milestones.isEmpty {
                let difficulty = AbstinenceSettings.difficulty(for: challenge.id)
                var awarded = AbstinenceSettings.awarded(for: challenge.id)
                for milestone in plan.milestones {
                    let coins = MilestoneBonus.abstinenceCoins(milestone, difficulty)
                    awarded.insert(milestone.rawValue)
                    let due = milestone.due(from: start, calendar: calendar)
                    if coins > 0 {
                        SimulatedDayLedger.book(CoinTransaction(
                            date: due,
                            title: "\(L("Bonus", "Bonus")): \(challenge.title) · \(milestone.label)",
                            amount: coins,
                            referenceID: challenge.id
                        ), in: context)
                    }
                    let noticeID = "\(challenge.id.uuidString)|\(milestone.rawValue)|\(start.timeIntervalSince1970)"
                    SimulatedDayLedger.record(.milestone(challengeID: challenge.id, raw: milestone.rawValue, noticeID: noticeID))
                    AbstinenceSettings.postNotice(AbstinenceNotice(
                        id: noticeID,
                        challengeID: challenge.id,
                        title: challenge.title,
                        milestone: milestone.rawValue,
                        coins: coins,
                        date: due
                    ))
                    let bonusTitle = challenge.title
                    let bonusMilestone = milestone
                    let bonusCoins = coins
                    Task {
                        await LififyNotifications.announceBonus(
                            id: noticeID,
                            title: AbstinenceCheer.title(for: bonusMilestone),
                            body: AbstinenceCheer.body(challenge: bonusTitle, milestone: bonusMilestone, coins: bonusCoins),
                            due: due
                        )
                    }
                }
                AbstinenceSettings.setAwarded(awarded, for: challenge.id)
                changed = true
            }
        }
        if changed { try? context.save() }
    }

    /// Starts the timer again and takes back what the run paid: its day and bonus coins, at most
    /// down to a balance of zero, and its XP, which no longer count. Bonuses of the new run can be
    /// earned again.
    public static func relapse(_ challenge: ChallengeItem, context: ModelContext, now: Date = AppClock.now) {
        guard challenge.category == .abstinence else { return }
        let start = challenge.startDate ?? challenge.createdAt
        bookForfeit(challenge, runStart: start, context: context, now: now)
        AbstinenceSettings.recordRelapse(
            AbstinenceRelapse(id: UUID(), date: now, lasted: AbstinenceRules.elapsed(from: start, to: now)),
            for: challenge.id
        )
        challenge.startDate = now
        AbstinenceSettings.clearAwarded(for: challenge.id)
        try? context.save()
        settle(context: context, now: now)
        let challengeID = challenge.id.uuidString
        let kept = Self.notificationIDs(challengeID: challenge.id, start: now)
        Task {
            await LififyNotifications.cancel(idPrefix: challengeID, keeping: kept)
            await ChallengeHooks.abstinenceChanged(context)
        }
    }

    /// Changes an abstinence challenge's difficulty and books the coin difference of the steps the
    /// running run has already reached, so their coins follow the new difficulty as their XP do.
    ///
    /// - Parameters:
    ///   - challenge: The abstinence challenge.
    ///   - difficulty: The new difficulty.
    ///   - context: The database context.
    ///   - now: The booking date.
    /// - Returns: The booked difference in coins, 0 when nothing changed.
    @discardableResult
    public static func changeDifficulty(_ challenge: ChallengeItem, to difficulty: AbstinenceDifficulty, context: ModelContext, now: Date = AppClock.now) -> Int {
        let old = AbstinenceSettings.difficulty(for: challenge.id)
        AbstinenceSettings.setDifficulty(difficulty, for: challenge.id)
        guard challenge.category == .abstinence, old != difficulty else { return 0 }
        let reached = AbstinenceSettings.awarded(for: challenge.id).compactMap(AbstinenceMilestone.init(rawValue:))
        let difference = reached.reduce(0) {
            $0 + MilestoneBonus.abstinenceCoins($1, difficulty) - MilestoneBonus.abstinenceCoins($1, old)
        }
        guard difference != 0 else { return 0 }
        SimulatedDayLedger.book(CoinTransaction(
            date: now,
            title: "\(L("Schwierigkeit angepasst", "Difficulty changed")): \(challenge.title)",
            amount: difference,
            referenceID: challenge.id
        ), in: context)
        try? context.save()
        return difference
    }

    /// Books the coins a run paid back out, capped so the wallet does not drop below zero.
    static func bookForfeit(_ challenge: ChallengeItem, runStart: Date, context: ModelContext, now: Date) {
        let transactions = (try? context.fetch(FetchDescriptor<CoinTransaction>())) ?? []
        let completions = (try? context.fetch(FetchDescriptor<ChallengeCompletion>())) ?? []
        let paid = AbstinenceRewards.runCoins(challengeID: challenge.id, runStart: runStart, completions: completions, transactions: transactions)
        let amount = AbstinenceRewards.forfeit(paid: paid, balance: ChallengeService.walletBalance(transactions: transactions))
        guard amount > 0 else { return }
        SimulatedDayLedger.book(CoinTransaction(
            date: now, title: "\(L("Rückfall", "Relapse")): \(challenge.title)", amount: -amount, referenceID: challenge.id
        ), in: context)
    }

    /// Lists the notification IDs of one run.
    public static func notificationIDs(challengeID: UUID, start: Date) -> Set<String> {
        Set(AbstinenceMilestone.allCases.map {
            "\(challengeID.uuidString)|\($0.rawValue)|\(start.timeIntervalSince1970)"
        })
    }
}

/// The coin rules of abstinence: a small daily amount, large step bonuses, and a relapse that
/// takes back what the run paid.
public enum AbstinenceRewards {
    /// The coins of one clean day: a third of the challenge's coins, at least one while it pays any.
    public static func dailyCoins(_ rewardCoins: Int) -> Int {
        guard rewardCoins > 0 else { return 0 }
        return max(1, Int((Double(rewardCoins) / 3).rounded()))
    }

    /// The coins a run paid: its day payouts and its step bonuses.
    ///
    /// - Parameters:
    ///   - challengeID: The abstinence challenge.
    ///   - runStart: The start of the run that ends.
    ///   - completions: All check-offs; the challenge's days from the run's first day count.
    ///   - transactions: All coin bookings.
    /// - Returns: The sum of the run's positive bookings.
    public static func runCoins(challengeID: UUID, runStart: Date, completions: [ChallengeCompletion],
                                transactions: [CoinTransaction], calendar: Calendar = .current) -> Int {
        let firstDay = calendar.startOfDay(for: runStart)
        let days = Set(completions.filter { $0.challengeID == challengeID && $0.date >= firstDay }.map(\.id))
        return transactions.reduce(0) { sum, transaction in
            guard transaction.amount > 0, let reference = transaction.referenceID else { return sum }
            let isDay = days.contains(reference)
            let isBonus = reference == challengeID && transaction.date >= runStart
            return isDay || isBonus ? sum + transaction.amount : sum
        }
    }

    /// What a relapse takes back: all the run paid, but never more than the wallet holds.
    public static func forfeit(paid: Int, balance: Int) -> Int {
        min(max(paid, 0), max(balance, 0))
    }
}
