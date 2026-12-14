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
                            title: "\(Strings.Challenges.bonus): \(challenge.title) · \(milestone.label)",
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
            if reconcileStepCoins(challenge, context: context, now: now) != 0 { changed = true }
            AbstinenceExceptionOffer.refresh(challenge, context: context)
            if context.hasChanges { changed = true }
        }
        if changed { try? context.save() }
    }

    /// Brings the bonus bookings of the running run in line with today's step table and difficulty,
    /// so the coins in the wallet always match what the steps show. Each reached step's bonus is
    /// set to its current amount in place; a missing one is booked at its due time, and the older
    /// "difficulty changed" corrections of the run are removed because the bonuses now carry it.
    /// Earlier runs stay as booked, since their relapse already took their coins back.
    ///
    /// - Parameters:
    ///   - challenge: The abstinence challenge.
    ///   - context: The database context.
    ///   - now: The current time; only steps of the run started before it count.
    /// - Returns: How much the wallet changed in coins.
    @discardableResult
    public static func reconcileStepCoins(_ challenge: ChallengeItem, context: ModelContext, now: Date = AppClock.now) -> Int {
        guard challenge.category == .abstinence else { return 0 }
        let start = challenge.startDate ?? challenge.createdAt
        let difficulty = AbstinenceSettings.difficulty(for: challenge.id)
        let reached = AbstinenceSettings.awarded(for: challenge.id).compactMap(AbstinenceMilestone.init(rawValue:))
        let run = runBookings(of: challenge, since: start, context: context)
        var change = 0
        for milestone in reached {
            let due = milestone.due(from: start)
            let target = MilestoneBonus.abstinenceCoins(milestone, difficulty)
            if let booking = run.bonuses.first(where: { abs($0.date.timeIntervalSince(due)) < 1 }) {
                change += target - booking.amount
                if booking.amount != target { booking.amount = target }
            } else if target > 0 {
                change += target
                SimulatedDayLedger.book(CoinTransaction(
                    date: due,
                    title: "\(Strings.Challenges.bonus): \(challenge.title) · \(milestone.label)",
                    amount: target,
                    referenceID: challenge.id
                ), in: context)
            }
        }
        for correction in run.corrections {
            change -= correction.amount
            context.delete(correction)
        }
        return change
    }

    /// The step bonuses and difficulty corrections booked for a run since its start.
    private static func runBookings(of challenge: ChallengeItem, since start: Date, context: ModelContext)
        -> (bonuses: [CoinTransaction], corrections: [CoinTransaction]) {
        let id: UUID? = challenge.id
        let descriptor = FetchDescriptor<CoinTransaction>(predicate: #Predicate { $0.referenceID == id })
        let run = ((try? context.fetch(descriptor)) ?? []).filter { $0.date >= start.addingTimeInterval(-1) }
        let bonuses = run.filter { $0.title.hasPrefix("Bonus: ") }
        let corrections = run.filter { $0.title.hasPrefix("Schwierigkeit angepasst") || $0.title.hasPrefix("Difficulty changed") }
        return (bonuses, corrections)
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

    /// Changes an abstinence challenge's difficulty and resets the bonuses of the steps the running
    /// run has already reached to the new amounts, so their coins follow the difficulty as their XP do.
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
        let difference = reconcileStepCoins(challenge, context: context, now: now)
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
            date: now, title: "\(Strings.General.relapse): \(challenge.title)", amount: -amount, referenceID: challenge.id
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
