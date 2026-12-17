import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import Foundation
import SwiftData

/// Builds the next daily pushes from the current challenges, events, and forecasts.
@MainActor
enum DailyBriefingService {
    /// Schedules the morning briefings of the coming days.
    static func refresh(context: ModelContext) async {
        guard LififyNotifications.briefingEnabled else {
            await LififyNotifications.cancelBriefings()
            return
        }
        guard await LififyNotifications.requestAccess() else { return }
        let calendar = Calendar.autoupdatingCurrent
        let today = calendar.startOfDay(for: Date())
        var items: [NoticeDraft] = []
        for offset in 0..<7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            let weekday = calendar.component(.weekday, from: day)
            guard LififyNotifications.dayEnabled(weekday) else { continue }
            let clock = LififyNotifications.clock(for: weekday)
            guard let fire = calendar.date(bySettingHour: clock.hour, minute: clock.minute, second: 0, of: day),
                  fire > Date()
            else { continue }
            let stamp = dayStamp(day, calendar: calendar)
            items.append(NoticeDraft(
                id: "lifify.briefing.\(stamp)",
                title: NoticeVoice.pick([
                    Strings.General.yourDayAtAGlance,
                    Strings.General.readyForToday,
                    Strings.General.aQuickLookAtToday
                ], seed: stamp),
                body: body(for: day, context: context, calendar: calendar),
                wanted: fire,
                kind: .briefing
            ))
        }
        await LififyNotifications.replaceBriefings(items)
    }

    /// Evening nudges, clock-time nudges, streak warnings, and the birthday note.
    /// These follow the real clock, so a developer day does not move Notification Center.
    static func scheduleFollowUps(context: ModelContext, sessions: [WorkoutSession] = []) async {
        guard await LififyNotifications.requestAccess() else { return }
        let calendar = Calendar.autoupdatingCurrent
        let now = Date()
        let today = calendar.startOfDay(for: now)
        let days = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let challenges = (try? context.fetch(FetchDescriptor<ChallengeItem>())) ?? []
        let completions = (try? context.fetch(FetchDescriptor<ChallengeCompletion>())) ?? []
        let events = (try? context.fetch(FetchDescriptor<ChallengeCalendarEvent>())) ?? []
        var plans: [ChallengeNudgeDay] = []
        var streaks: [ChallengeNudgeRequest] = []
        for day in days {
            var items: [ChallengeNudgeItem] = []
            for challenge in challenges where !challenge.isArchived {
                if ChallengeCheckoff.followsNutrition(challenge.externalIdentifier) {
                    if let item = nutritionItem(challenge, on: day, sessions: sessions, calendar: calendar) { items.append(item) }
                } else if ChallengeCheckoff.followsSteps(challenge.externalIdentifier) {
                    if let item = stepItem(challenge, on: day, calendar: calendar) { items.append(item) }
                } else if challenge.category != .abstinence {
                    let due = ChallengeService.isDue(challenge, on: day)
                    let done = ChallengeService.isCompleted(challenge, on: day, completions: completions)
                    if due && !done {
                        let linked = ChallengeTimeStore.linkedEvents(for: challenge.id, in: events)
                        items.append(ChallengeNudgeItem(
                            id: challenge.id,
                            title: challenge.title,
                            clocks: ChallengeNudgePlan.clocks(from: linked.map(\.startDate), calendar: calendar),
                            isSport: challenge.category == .sport
                        ))
                    }
                }
                let status = ChallengeService.status(
                    for: challenge,
                    endingOn: day,
                    completions: completions,
                    events: events
                )
                if let warning = ChallengeNudgePlan.streakWarning(
                    id: challenge.id,
                    title: challenge.title,
                    streak: status.count,
                    atRisk: status.needsFreezeWarning,
                    recurrence: challenge.recurrence,
                    on: day,
                    now: now,
                    calendar: calendar
                ) {
                    streaks.append(warning)
                }
            }
            if !items.isEmpty {
                plans.append(ChallengeNudgeDay(day: day, items: items))
            }
        }
        let nudges = ChallengeNudgePlan.requests(days: plans, now: now, calendar: calendar, rules: .current) + streaks
        await LififyNotifications.replace(
            prefix: ChallengeNudgePlan.nudgePrefix,
            drafts: nudges.map { NoticeDraft(id: $0.id, title: $0.title, body: $0.body, wanted: $0.fire, kind: $0.kind) }
        )
        var birthday: [NoticeDraft] = []
        if let birth = UserProfile.birth(),
           let fire = BirthdayCheer.nextFire(
               birth: birth,
               awardedYear: UserProfile.awardedYear(),
               now: now,
               calendar: calendar
           ) {
            let year = calendar.component(.year, from: fire)
            birthday.append(NoticeDraft(
                id: "\(ChallengeNudgePlan.birthdayPrefix)\(year)",
                title: BirthdayCheer.title(),
                body: BirthdayCheer.body(),
                wanted: fire,
                kind: .reminder
            ))
        }
        await LififyNotifications.replace(
            prefix: ChallengeNudgePlan.birthdayPrefix,
            drafts: birthday
        )
    }

    /// The evening note of the calorie challenge with the day's numbers instead of a plain reminder.
    ///
    /// It comes on every day of the challenge, also when the goal is already met, because it reports
    /// how the day stands. Future days know no meals yet and say the target.
    ///
    /// - Parameters:
    ///   - challenge: The calorie challenge.
    ///   - day: The day of the note.
    ///   - sessions: The finished workouts, which raise the target.
    ///   - calendar: The calendar of the day.
    /// - Returns: The note, or `nil` without body data or on a day the challenge does not run.
    private static func nutritionItem(
        _ challenge: ChallengeItem,
        on day: Date,
        sessions: [WorkoutSession],
        calendar: Calendar
    ) -> ChallengeNudgeItem? {
        guard ChallengeService.isDue(challenge, on: day) else { return nil }
        let measures = UserBody.current()
        let target = NutritionPlan.dayTarget(
            measures: measures,
            birth: UserProfile.birth(),
            on: day,
            trained: NutritionPlan.trained(on: day, sessions: sessions, calendar: calendar),
            calendar: calendar
        )
        let key = NutritionPlan.dayKey(day, calendar: calendar)
        let eaten = NutritionPlan.rounded(.calories, meals: NutritionPlan.onDay(key, meals: MealLog.all()).filter { $0.status == .confirmed })
        guard let note = CalorieNudge.note(goal: measures.goal, target: target, eaten: eaten) else { return nil }
        return ChallengeNudgeItem(id: challenge.id, title: challenge.title, clocks: [], eveningTitle: note.title, eveningBody: note.body)
    }

    /// The evening note of the step challenge with the steps read last on that day.
    ///
    /// - Parameters:
    ///   - challenge: The step challenge.
    ///   - day: The day of the note.
    ///   - calendar: The calendar of the day.
    /// - Returns: The note, or `nil` without a goal.
    private static func stepItem(_ challenge: ChallengeItem, on day: Date, calendar: Calendar) -> ChallengeNudgeItem? {
        let cached = AppleHealthSync.cachedTodaySteps(now: day)
        guard let note = StepChallenge.note(steps: cached?.count, readAt: cached?.readAt) else { return nil }
        return ChallengeNudgeItem(id: challenge.id, title: challenge.title, clocks: [], eveningTitle: note.title, eveningBody: note.body)
    }

    /// Schedules the upcoming abstinence milestones and drops every planned one that no longer
    /// belongs to a running abstinence challenge.
    ///
    /// A deleted challenge or a restarted run left its planned notices in iOS, which then arrived
    /// with coins that were never paid.
    static func scheduleAbstinence(context: ModelContext) async {
        guard await LififyNotifications.requestAccess() else { return }
        let challenges = (try? context.fetch(FetchDescriptor<ChallengeItem>())) ?? []
        let now = Date()
        let wanted = AbstinenceNoticePlan.ids(for: challenges, now: now)
        await LififyNotifications.cancel(matching: AbstinenceNoticePlan.isAbstinenceNotice, keeping: wanted)
        var drafts: [NoticeDraft] = []
        for challenge in challenges where challenge.category == .abstinence && !challenge.isArchived {
            let start = challenge.startDate ?? challenge.createdAt
            let awarded = AbstinenceSettings.awarded(for: challenge.id)
            for milestone in AbstinenceMilestone.allCases where !awarded.contains(milestone.rawValue) {
                let due = milestone.due(from: start)
                let id = "\(challenge.id.uuidString)|\(milestone.rawValue)|\(start.timeIntervalSince1970)"
                guard due > now else { continue }
                let coins = MilestoneBonus.abstinenceCoins(milestone, AbstinenceSettings.difficulty(for: challenge.id))
                drafts.append(NoticeDraft(
                    id: id,
                    title: AbstinenceCheer.title(for: milestone),
                    body: AbstinenceCheer.body(challenge: challenge.title, milestone: milestone, coins: coins),
                    wanted: due,
                    kind: .milestone,
                    followsDeviceTimeZone: false
                ))
            }
        }
        await LififyNotifications.place(drafts)
    }

    /// Builds one day's briefing text.
    private static func body(for day: Date, context: ModelContext, calendar: Calendar) -> String {
        let storedEvents = (try? context.fetch(FetchDescriptor<ChallengeCalendarEvent>())) ?? []
        let events = storedEvents
            .filter { !$0.isReminderSuggestion && calendar.isDate($0.startDate, inSameDayAs: day) }
            .sorted { $0.startDate < $1.startDate }
            .map { DailyBriefingLine(title: $0.title, detail: AppDate.time($0.startDate)) }
        let challenges = ((try? context.fetch(FetchDescriptor<ChallengeItem>())) ?? [])
            .filter { !$0.isArchived && $0.category != .abstinence && ChallengeService.isDue($0, on: day) }
            .prefix(6)
            .map { DailyBriefingLine(title: $0.title, detail: "+\($0.rewardCoins)") }
        let rewardItems = (try? context.fetch(FetchDescriptor<RewardItem>())) ?? []
        let rewards = storedEvents.compactMap { event -> DailyBriefingLine? in
            guard !event.isReminderSuggestion,
                  let rewardID = event.linkedRewardID,
                  let reward = rewardItems.first(where: { $0.id == rewardID }),
                  let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: day), to: calendar.startOfDay(for: event.startDate)).day,
                  days >= 0, days <= 14
            else { return nil }
            return DailyBriefingLine(title: reward.title, detail: "\(reward.price) · \(days)d")
        }.prefix(3)
        let costs = ((try? context.fetch(FetchDescriptor<FixedCost>())) ?? [])
            .filter { $0.isActive && occurs($0, on: day, calendar: calendar) }
            .prefix(4)
            .map { DailyBriefingLine(title: $0.name, detail: Money.string(cents: $0.amountCents)) }
        return DailyBriefing.text(
            events: events,
            challenges: Array(challenges),
            rewards: Array(rewards),
            expenses: Array(costs)
        )
    }

    /// Says whether a fixed cost falls on a day.
    private static func occurs(_ cost: FixedCost, on day: Date, calendar: Calendar) -> Bool {
        guard let limit = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: day)) else { return false }
        return CalendarService.nextOccurrences(
            firstDate: cost.firstChargeDate,
            cadence: cost.cadence,
            rule: cost.dueRule,
            day: cost.dayOfMonth,
            endDate: cost.endChargeDate,
            through: limit
        ).contains { calendar.isDate($0, inSameDayAs: day) }
    }

    /// Formats a day for notification IDs.
    private static func dayStamp(_ day: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: day)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

}
