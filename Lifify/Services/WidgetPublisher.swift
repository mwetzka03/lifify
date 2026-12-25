import ActivityKit
import Foundation
import LififyChallenges
import LififyCore
import LififyFinance
import LififyHealth
import SwiftData
import WidgetKit

/// Builds the data the widgets show and books the check-offs made in them.
@MainActor
enum WidgetPublisher {
    /// Books waiting check-offs, writes a new snapshot, and reloads the widgets.
    static func refresh(context: ModelContext, plans: [WorkoutPlan], sessions: [WorkoutSession] = []) {
        guard let folder = WidgetStore.directory else { return }
        applyPending(context: context, folder: folder)
        WidgetStore.write(snapshot(context: context, plans: plans, sessions: sessions), in: folder)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Updates only the amounts, for a booking made without the app on screen.
    ///
    /// The rest of the snapshot, such as the next training, stays as the app last wrote it.
    static func refreshFinance(context: ModelContext, now: Date = .now) {
        UltronWriter.refreshAfterBackgroundBooking(context: context, now: now)
        guard let folder = WidgetStore.directory, var snapshot = WidgetStore.read(in: folder) else { return }
        snapshot.finance = FinanceLockSettings.widgetsMayShowAmounts ? finance(context: context, now: now) : nil
        snapshot.generatedAt = now
        WidgetStore.write(snapshot, in: folder)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Updates only today's steps, for a step update while the app is not on screen.
    static func refreshSteps(now: Date = .now) {
        guard let folder = WidgetStore.directory, var snapshot = WidgetStore.read(in: folder) else { return }
        snapshot.steps = AppleHealthSync.cachedTodaySteps(now: now).map { WidgetSteps(count: $0.count, readAt: $0.readAt) }
        WidgetStore.write(snapshot, in: folder)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Books the widget's queue at once in the app's process, for a check-off from the widget,
    /// and updates the challenges, coins, and streak the widgets show.
    ///
    /// - Parameter folder: The shared folder of the queue.
    static func bookWidgetQueue(folder: URL?) {
        guard let context = try? IntentStore.context() else { return }
        applyPending(context: context, folder: folder)
        refreshChallenges(context: context, folder: folder)
    }

    /// Rewrites the challenge part of the snapshot; the rest stays as the app last wrote it.
    static func refreshChallenges(context: ModelContext, folder: URL?, now: Date = .now) {
        guard let folder, var snapshot = WidgetStore.read(in: folder) else { return }
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now
        snapshot.challengesByDay = [
            now.dayKey: challenges(context: context, on: now),
            tomorrow.dayKey: challenges(context: context, on: tomorrow)
        ]
        snapshot.coins = ChallengeService.walletBalance(transactions: (try? context.fetch(FetchDescriptor<CoinTransaction>())) ?? [])
        snapshot.longestStreak = longestStreak(context: context, now: now)
        snapshot.generatedAt = now
        WidgetStore.write(snapshot, in: folder)
    }

    /// Books the widget's check-offs with the app's rules.
    ///
    /// - Parameters:
    ///   - context: The database context.
    ///   - folder: The shared folder.
    static func applyPending(context: ModelContext, folder: URL?) {
        let queue = WidgetStore.pending(in: folder)
        guard !queue.isEmpty else { return }
        for item in queue {
            _ = SiriActions.checkOff(id: item.challengeID, context: context, now: item.date)
        }
        WidgetStore.clear(queue, in: folder)
    }

    /// Builds the snapshot. Amounts stay out while the Finance lock hides them from widgets.
    ///
    /// - Parameters:
    ///   - context: The database context.
    ///   - plans: The training plans.
    ///   - now: The current time.
    /// - Returns: The data for all widgets.
    static func snapshot(context: ModelContext, plans: [WorkoutPlan], sessions: [WorkoutSession] = [], now: Date = .now) -> WidgetSnapshot {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now
        let events = ((try? context.fetch(FetchDescriptor<ChallengeCalendarEvent>())) ?? [])
            .filter { !$0.isReminderSuggestion && $0.endDate > now }
            .sorted { $0.startDate < $1.startDate }
        return WidgetSnapshot(
            generatedAt: now,
            isGerman: AppDefaults.store.string(forKey: "appLanguage") != "en",
            // The widgets get the palette the app shows, so "Random" matches this run's pick.
            paletteRaw: AppPalette.resolved(AppDefaults.store.string(forKey: AppPalette.storageKey) ?? "").rawValue,
            finance: FinanceLockSettings.widgetsMayShowAmounts ? finance(context: context, now: now) : nil,
            hasFinanceLock: FinanceLockSettings.isEnabled,
            challengesByDay: [
                now.dayKey: challenges(context: context, on: now),
                tomorrow.dayKey: challenges(context: context, on: tomorrow)
            ],
            nextSlot: events.first { Calendar.current.isDate($0.startDate, inSameDayAs: now) }
                .map { WidgetAppointment(title: $0.title, date: $0.startDate) },
            nextTraining: nextTraining(context: context, plans: plans, sessions: sessions, now: now),
            coins: ChallengeService.walletBalance(transactions: (try? context.fetch(FetchDescriptor<CoinTransaction>())) ?? []),
            longestStreak: longestStreak(context: context, now: now),
            steps: AppleHealthSync.cachedTodaySteps(now: now).map { WidgetSteps(count: $0.count, readAt: $0.readAt) },
            level: level(context: context, now: now)
        )
    }

    /// The level and rank as the Achievements tab counts them.
    private static func level(context: ModelContext, now: Date) -> WidgetLevel {
        let challenges = (try? context.fetch(FetchDescriptor<ChallengeItem>())) ?? []
        let completions = (try? context.fetch(FetchDescriptor<ChallengeCompletion>())) ?? []
        let progress = LevelRules.progress(totalXP: ExperienceRules.total(challenges: challenges, completions: completions, now: now))
        return WidgetLevel(level: progress.level, rankTitle: progress.rankLabel, rankSymbol: progress.rank.symbol, fraction: progress.fraction)
    }

    /// The budget and depot amounts.
    private static func finance(context: ModelContext, now: Date) -> WidgetFinance {
        let budget = HomeBudget.current(context: context, now: now)
        let holdings = (try? context.fetch(FetchDescriptor<PortfolioHolding>())) ?? []
        let performance = holdings.reduce(HoldingPerformance()) { $0.adding(holdingPerformance($1)) }
        return WidgetFinance(
            remainingCents: budget.remaining,
            plannedCents: budget.planned,
            dailyCents: budget.dailyAllowance(now: now),
            depotCents: HoldingMaintenance.marketValue(of: holdings, through: now),
            depotChangeCents: performance.dayCents
        )
    }

    /// The open challenges of a day. Abstinence runs by itself and is left out.
    private static func challenges(context: ModelContext, on day: Date) -> [WidgetChallenge] {
        SiriActions.openChallenges(context: context, now: day)
            .filter { $0.category != .abstinence }
            .map { challenge in
                WidgetChallenge(
                    id: challenge.id,
                    title: challenge.title,
                    canCheckOff: SiriActions.canCheckOff(challenge),
                    planID: WorkoutLinkStore.planIDs(forChallenge: challenge.id).first
                )
            }
    }

    /// The next open training from the calendar, following the weekly rotation of shared plans like Home does.
    private static func nextTraining(context: ModelContext, plans: [WorkoutPlan], sessions: [WorkoutSession], now: Date) -> WidgetAppointment? {
        let events = (try? context.fetch(FetchDescriptor<ChallengeCalendarEvent>())) ?? []
        let horizon = Calendar.current.date(byAdding: .day, value: 28, to: now) ?? now
        return TrainingAgenda.items(events: events, plans: plans, sessions: sessions, from: now, to: horizon)
            .first { !$0.isDone }
            .map { WidgetAppointment(title: $0.planName, date: $0.date, planID: $0.planID) }
    }

    /// The longest streak that is running.
    static func longestStreak(context: ModelContext, now: Date) -> Int {
        let challenges = (try? context.fetch(FetchDescriptor<ChallengeItem>())) ?? []
        let completions = ChallengeCompletionIndex((try? context.fetch(FetchDescriptor<ChallengeCompletion>())) ?? [])
        let events = (try? context.fetch(FetchDescriptor<ChallengeCalendarEvent>())) ?? []
        return challenges
            .filter { !$0.isArchived && StreakSettings.isEnabled(for: $0.id) }
            .map { ChallengeService.status(for: $0, endingOn: now, completions: completions.completions(for: $0.id), events: events).count }
            .max() ?? 0
    }
}

/// Shows the running training on the Lock Screen and in the Dynamic Island.
@MainActor
final class WorkoutActivityController {
    private typealias WorkoutActivity = Activity<WorkoutActivityAttributes>
    private var activityID: String?

    /// Starts the Live Activity, when the person allows them.
    func start(planName: String, startedAt: Date, state: WorkoutActivityAttributes.ContentState) {
        guard activityID == nil, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        activityID = (try? WorkoutActivity.request(
            attributes: WorkoutActivityAttributes(planName: planName, startedAt: startedAt),
            content: ActivityContent(state: state, staleDate: nil)
        ))?.id
    }

    /// Updates exercise, set, and rest.
    func update(_ state: WorkoutActivityAttributes.ContentState) {
        guard let activityID else { return }
        Task.detached { await Self.push(state, to: activityID) }
    }

    /// Ends the Live Activity.
    func end() {
        guard let activityID else { return }
        self.activityID = nil
        Task.detached { await Self.finish(activityID) }
    }

    /// Sends a new state to the running activity.
    private nonisolated static func push(_ state: WorkoutActivityAttributes.ContentState, to id: String) async {
        guard let activity = WorkoutActivity.activities.first(where: { $0.id == id }) else { return }
        await activity.update(ActivityContent(state: state, staleDate: nil))
    }

    /// Removes the activity from the screen.
    private nonisolated static func finish(_ id: String) async {
        guard let activity = WorkoutActivity.activities.first(where: { $0.id == id }) else { return }
        await activity.end(nil, dismissalPolicy: .immediate)
    }
}
