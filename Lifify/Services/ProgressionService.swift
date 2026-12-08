import Foundation
import LififyChallenges
import LififyCore
import LififyFinance
import LififyHealth
import SwiftData

/// Reads the values the milestones measure from all areas, and pays new milestone steps and levels.
@MainActor
enum ProgressionService {
    /// The current values: depot value, trainings, check-offs, and the longest running streak.
    static func values(context: ModelContext, sessions: [WorkoutSession], now: Date = .now) -> MilestoneValues {
        let holdings = (try? context.fetch(FetchDescriptor<PortfolioHolding>())) ?? []
        let checks = (try? context.fetchCount(FetchDescriptor<ChallengeCompletion>())) ?? 0
        return MilestoneValues(
            depotCents: HoldingMaintenance.marketValue(of: holdings, through: now),
            workouts: sessions.count,
            checkOffs: checks,
            streak: WidgetPublisher.longestStreak(context: context, now: now)
        )
    }

    /// Adds the usual ladders once, marks new steps, and pays new levels.
    static func settle(context: ModelContext, sessions: [WorkoutSession]) {
        let accounts = (try? context.fetch(FetchDescriptor<Account>())) ?? []
        MilestoneStore.seedIfEmpty(hasDepot: accounts.contains { $0.kind == .portfolio })
        MilestoneStore.settle(values: values(context: context, sessions: sessions), context: context)
        let challenges = (try? context.fetch(FetchDescriptor<ChallengeItem>())) ?? []
        let completions = (try? context.fetch(FetchDescriptor<ChallengeCompletion>())) ?? []
        let progress = LevelRules.progress(totalXP: ExperienceRules.total(challenges: challenges, completions: completions))
        LevelRewards.settle(progress, context: context)
    }
}
