import Foundation
import LififyChallenges
import LififyCore
import LififyFinance
import LififyHealth
import SwiftData

/// Reads the values the milestones measure from all areas, and pays new milestone steps and levels.
@MainActor
enum ProgressionService {
    /// The built-in milestones whose data exists: the depot only with a depot, steps only with
    /// Apple Health; trainings, check-offs, and streaks always.
    static func availableKinds(context: ModelContext) -> Set<MilestoneKind> {
        let accounts = (try? context.fetch(FetchDescriptor<Account>())) ?? []
        var kinds: Set<MilestoneKind> = [.workouts, .checkOffs, .streak]
        if accounts.contains(where: { $0.kind == .portfolio }) { kinds.insert(.depotValue) }
        if accounts.contains(where: { $0.kind == .checking }) { kinds.insert(.emergencyFund) }
        if AppleHealthSync.isEnabled { kinds.formUnion([.steps, .stepsMonth, .stepsYear]) }
        return kinds
    }

    /// The current values: depot value, trainings, check-offs, longest running streak, steps,
    /// check-offs per challenge, and today's account balances.
    static func values(context: ModelContext, sessions: [WorkoutSession], now: Date = .now) -> MilestoneValues {
        let holdings = (try? context.fetch(FetchDescriptor<PortfolioHolding>())) ?? []
        let completions = (try? context.fetch(FetchDescriptor<ChallengeCompletion>())) ?? []
        let accounts = (try? context.fetch(FetchDescriptor<Account>())) ?? []
        return MilestoneValues(
            depotCents: HoldingMaintenance.marketValue(of: holdings, through: now),
            workouts: sessions.count,
            checkOffs: completions.count,
            streak: WidgetPublisher.longestStreak(context: context, now: now),
            steps: AppleHealthSync.cachedTotalSteps,
            monthSteps: AppleHealthSync.cachedMonthSteps(now: now),
            yearSteps: AppleHealthSync.cachedYearSteps(now: now),
            challengeCounts: Dictionary(grouping: completions, by: \.challengeID).mapValues(\.count),
            accountBalances: balances(accounts: accounts, context: context),
            checkingAccountIDs: accounts.filter { $0.kind == .checking }.map(\.id),
            monthlyCostCents: EmergencyCoverage.monthlyCosts(
                costs: (try? context.fetch(FetchDescriptor<FixedCost>())) ?? [],
                budgets: (try? context.fetch(FetchDescriptor<VariableBudget>())) ?? [],
                now: now
            ),
            now: now
        )
    }

    /// Today's balance of each cash account, for the emergency fund.
    private static func balances(accounts: [Account], context: ModelContext) -> [UUID: Int] {
        let cash = accounts.filter { $0.kind != .portfolio && $0.kind != .savingsGroup }
        guard !cash.isEmpty else { return [:] }
        let entries = (try? context.fetch(FetchDescriptor<LedgerEntry>())) ?? []
        return Dictionary(uniqueKeysWithValues: cash.map { ($0.id, FinanceService.currentBalance(for: $0, entries: entries)) })
    }

    /// Adds missing built-in ladders, marks new steps, and pays new levels.
    /// New steps and levels are announced, except on the very first check, which only counts the past.
    static func settle(context: ModelContext, sessions: [WorkoutSession]) {
        MilestoneStore.ensureBuiltIns(available: availableKinds(context: context))
        let firstMilestoneCheck = LinkTable.map(.levelRewarded)["milestones"] == nil
        let current = values(context: context, sessions: sessions)
        let steps = MilestoneStore.settle(values: current, context: context)
        // Badges stay once earned, so a month or year that starts again keeps them.
        let freshBadges = StepBadgeStore.record(values: current)
        let challenges = (try? context.fetch(FetchDescriptor<ChallengeItem>())) ?? []
        WeeklyBonus.ensure(challenges: challenges)
        let completions = (try? context.fetch(FetchDescriptor<ChallengeCompletion>())) ?? []
        let progress = LevelRules.progress(totalXP: ExperienceRules.total(challenges: challenges, completions: completions))
        let levels = LevelRewards.settle(progress, context: context)
        if !firstMilestoneCheck {
            // New badges also show in the app with their medal, not only as a system notice.
            BadgeCelebration.shared.announce(BadgeCelebration.earned(reachedSteps: steps, freshStepBadges: freshBadges))
            for (ladder, step) in steps {
                let text = ProgressionNotices.milestone(ladder, step: step)
                LififyNotifications.send(id: "milestone-\(ladder.id.uuidString)-\(step)", title: text.title, body: text.body, route: ProgressionNotices.route)
            }
        }
        if let level = LevelCelebration.levelToCelebrate(paidLevels: levels, isFirstCheck: firstMilestoneCheck) {
            LevelCelebration.shared.announce(level)
        }
        for level in levels {
            let text = ProgressionNotices.level(level)
            LififyNotifications.send(id: "level-\(level)", title: text.title, body: text.body, route: ProgressionNotices.route)
        }
    }

    /// Reads the step total from Apple Health first, then settles.
    static func refreshAndSettle(context: ModelContext, sessions: [WorkoutSession]) async {
        await AppleHealthSync.refreshTotalSteps()
        settle(context: context, sessions: sessions)
    }
}
