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
        if AppleHealthSync.isEnabled { kinds.formUnion([.steps, .stepsMonth, .stepsYear]) }
        return kinds
    }

    /// The current values: depot value, trainings, check-offs, longest running streak, all steps.
    static func values(context: ModelContext, sessions: [WorkoutSession], now: Date = .now) -> MilestoneValues {
        let holdings = (try? context.fetch(FetchDescriptor<PortfolioHolding>())) ?? []
        let checks = (try? context.fetchCount(FetchDescriptor<ChallengeCompletion>())) ?? 0
        return MilestoneValues(
            depotCents: HoldingMaintenance.marketValue(of: holdings, through: now),
            workouts: sessions.count,
            checkOffs: checks,
            streak: WidgetPublisher.longestStreak(context: context, now: now),
            steps: AppleHealthSync.cachedTotalSteps,
            bestMonthSteps: AppleHealthSync.cachedBestMonthSteps,
            bestYearSteps: AppleHealthSync.cachedBestYearSteps
        )
    }

    /// Adds missing built-in ladders, marks new steps, and pays new levels.
    static func settle(context: ModelContext, sessions: [WorkoutSession]) {
        MilestoneStore.ensureBuiltIns(available: availableKinds(context: context))
        MilestoneStore.settle(values: values(context: context, sessions: sessions), context: context)
        let challenges = (try? context.fetch(FetchDescriptor<ChallengeItem>())) ?? []
        let completions = (try? context.fetch(FetchDescriptor<ChallengeCompletion>())) ?? []
        let progress = LevelRules.progress(totalXP: ExperienceRules.total(challenges: challenges, completions: completions))
        LevelRewards.settle(progress, context: context)
    }

    /// Reads the step total from Apple Health first, then settles.
    static func refreshAndSettle(context: ModelContext, sessions: [WorkoutSession]) async {
        await AppleHealthSync.refreshTotalSteps()
        settle(context: context, sessions: sessions)
    }
}
