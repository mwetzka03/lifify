import Foundation
import LififyCore
import SwiftData

/// The rules for due days, streaks, coins, and purchases.
@MainActor
public enum ChallengeService {
    /// Says whether a challenge is due on a day.
    public static func isDue(_ challenge: ChallengeItem, on date: Date) -> Bool {
        guard !challenge.isArchived else { return false }
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: date)
        if let start = challenge.startDate, day < calendar.startOfDay(for: start) { return false }
        if let end = challenge.endDate, day > calendar.startOfDay(for: end) { return false }
        let interval = max(
            ReminderLinkStore.metadata(for: challenge.externalIdentifier)?.interval ?? 1,
            1
        )

        switch challenge.recurrence {
        case .none:
            guard let start = challenge.startDate else { return false }
            return calendar.isDate(start, inSameDayAs: day)
        case .irregular:
            return true
        case .daily:
            guard let start = challenge.startDate else { return true }
            let distance = calendar.dateComponents(
                [.day],
                from: calendar.startOfDay(for: start),
                to: day
            ).day ?? 0
            return distance.isMultiple(of: interval)
        case .weekly:
            guard challenge.weekdaySet.contains(calendar.component(.weekday, from: day)) else {
                return false
            }
            guard let start = challenge.startDate,
                  let startWeek = calendar.dateInterval(of: .weekOfYear, for: start)?.start,
                  let selectedWeek = calendar.dateInterval(of: .weekOfYear, for: day)?.start
            else {
                return true
            }
            let weeks = (calendar.dateComponents([.day], from: startWeek, to: selectedWeek).day ?? 0) / 7
            return weeks.isMultiple(of: interval)
        case .monthly:
            guard let start = challenge.startDate else { return false }
            guard calendar.component(.day, from: start) == calendar.component(.day, from: day) else {
                return false
            }
            let components = calendar.dateComponents(
                [.year, .month],
                from: calendar.startOfDay(for: start),
                to: day
            )
            let months = (components.year ?? 0) * 12 + (components.month ?? 0)
            return months.isMultiple(of: interval)
        case .yearly:
            guard let start = challenge.startDate,
                  calendar.component(.month, from: start) == calendar.component(.month, from: day),
                  calendar.component(.day, from: start) == calendar.component(.day, from: day)
            else {
                return false
            }
            let years = calendar.dateComponents(
                [.year],
                from: calendar.startOfDay(for: start),
                to: day
            ).year ?? 0
            return years.isMultiple(of: interval)
        }
    }

    /// Says whether the challenge was done on that day.
    public static func isCompleted(_ challenge: ChallengeItem, on date: Date, completions: [ChallengeCompletion]) -> Bool {
        completions.contains { $0.challengeID == challenge.id && Calendar.current.isDate($0.date, inSameDayAs: date) }
    }

    /// The challenges a day's agenda shows: those due or done that day, and on a past day only those
    /// that were done, so a missed training does not linger. A check-off on a day the challenge was
    /// not planned for, such as a training on a free Saturday, still shows on that day. Abstinence
    /// never shows: it runs on its own timer.
    ///
    /// - Parameters:
    ///   - challenges: The challenges to look at.
    ///   - day: The shown day.
    ///   - completions: All check-offs.
    ///   - now: Today, which is still open.
    /// - Returns: The challenges in their given order.
    public static func agenda(_ challenges: [ChallengeItem], on day: Date, completions: [ChallengeCompletion], now: Date = AppClock.now) -> [ChallengeItem] {
        // Abstinence runs on its own timer and is never a task of the day, so no day list shows it.
        let challenges = challenges.filter { $0.category != .abstinence }
        let done = { (challenge: ChallengeItem) in isCompleted(challenge, on: day, completions: completions) }
        guard Calendar.current.startOfDay(for: day) < Calendar.current.startOfDay(for: now) else {
            return challenges.filter { isDue($0, on: day) || done($0) }
        }
        return challenges.filter(done)
    }

    /// A streak with the current period's progress.
    public struct StreakStatus: Equatable {
        public var count: Int
        public var required: Int
        public var done: Int
        public var freezeKeys: [String]
        public var needsFreezeWarning: Bool

        public init(count: Int, required: Int, done: Int, freezeKeys: [String], needsFreezeWarning: Bool) {
            self.count = count
            self.required = required
            self.done = done
            self.freezeKeys = freezeKeys
            self.needsFreezeWarning = needsFreezeWarning
        }
    }

    /// The streak follows the challenge frequency. Three dates in a week need three
    /// completions on any days of that week. Once a month needs one day in that month.
    /// A missed quota resets the streak when the period ends, unless freezes cover it: one freeze
    /// for each missing check-off, so three a week with one done needs two.
    /// Paused days (``ChallengePauseStore``) need nothing, so a pause neither breaks a streak nor
    /// uses a freeze.
    ///
    /// - Parameters:
    ///   - challenge: The challenge.
    ///   - date: The last day counted; its period is still open.
    ///   - completions: All check-offs.
    ///   - events: The calendar events that may schedule the challenge.
    ///   - streakState: The streak state to use instead of the stored one.
    ///   - usesStoredState: Whether the stored streak state and pauses are read.
    ///   - confirmedMeals: The confirmed meals per day, for the calorie challenge.
    ///   - pauses: The pauses to use instead of the stored ones.
    /// - Returns: The streak, the open period's progress, and the periods that used a freeze.
    public static func status(
        for challenge: ChallengeItem,
        endingOn date: Date,
        completions: [ChallengeCompletion],
        events: [ChallengeCalendarEvent],
        streakState: StreakSettings.State? = nil,
        usesStoredState: Bool = true,
        confirmedMeals: ((Date) -> Int)? = nil,
        pauses: [ChallengePause]? = nil
    ) -> StreakStatus {
        let state = usesStoredState
            ? (StreakSettings.isEnabled(for: challenge.id) ? StreakSettings.state(for: challenge.id) : nil)
            : streakState
        guard let state, state.enabled else {
            return StreakStatus(count: 0, required: 0, done: 0, freezeKeys: [], needsFreezeWarning: false)
        }
        let calendar = Calendar.current
        let enabledDay = calendar.startOfDay(for: state.enabledAt)
        let completedDays = Set(completions.filter { $0.challengeID == challenge.id }.map { calendar.startOfDay(for: $0.date) })
        guard let kind = periodKind(for: challenge.recurrence) else {
            let count = completedDays.filter { $0 >= enabledDay }.count
            return StreakStatus(count: count, required: 0, done: count, freezeKeys: [], needsFreezeWarning: false)
        }

        let rangeStart = calendar.startOfDay(for: challenge.startDate ?? state.enabledAt)
        let rangeEnd = challenge.endDate.map { calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: $0)) ?? $0 }
        let horizon = min(date, rangeEnd?.addingTimeInterval(-1) ?? date)
        let origin = max(rangeStart, enabledDay)
        guard horizon >= origin else {
            return StreakStatus(count: 0, required: 0, done: 0, freezeKeys: [], needsFreezeWarning: false)
        }

        let schedule = scheduleEvents(for: challenge, events: events)
        let paused = ChallengePauseStore.applies(to: challenge)
            ? (pauses ?? (usesStoredState ? ChallengePauseStore.all() : []))
            : []
        let interval = max(ReminderLinkStore.metadata(for: challenge.externalIdentifier)?.interval ?? 1, 1)
        let weeklyGoal = kind == .week ? weeklyGoal(for: challenge, schedule: schedule) : nil
        var streak = 0
        var freezesLeft = StreakFreeze.startingCount + max(state.purchased, 0)
        var used: [String] = []
        var currentRequired = 0
        var currentDone = 0
        let followsNutrition = ChallengeCheckoff.followsNutrition(challenge.externalIdentifier)
        let mealsOn: (Date) -> Int = { day in
            if let confirmedMeals { return confirmedMeals(day) }
            guard followsNutrition else { return 0 }
            return ChallengeHooks.confirmedMeals(day)
        }

        for period in periods(from: origin, through: horizon, kind: kind, calendar: calendar) {
            if let rangeEnd, period.start >= rangeEnd { continue }
            let required = quota(
                challenge: challenge,
                period: period,
                kind: kind,
                schedule: schedule,
                interval: interval,
                rangeStart: rangeStart,
                rangeEnd: rangeEnd,
                pauses: paused,
                weeklyGoal: weeklyGoal,
                calendar: calendar
            )
            let windowEnd = rangeEnd.map { min(period.end, $0) } ?? period.end
            let done = completedDays.filter { $0 >= max(period.start, rangeStart) && $0 < windowEnd }.count
            let isOpen = period.start <= date && date < period.end
            if followsNutrition, kind == .day, !StreakFreeze.countsDay(followsNutrition: true, confirmedMeals: mealsOn(period.start)) {
                if isOpen {
                    currentRequired = 0
                    currentDone = done
                }
                streak += done
                continue
            }
            if required <= 0 {
                if isOpen {
                    currentRequired = 0
                    currentDone = done
                }
                streak += done
                continue
            }
            if isOpen {
                currentRequired = required
                currentDone = done
                streak += done
                continue
            }
            let shortfall = required - done
            if shortfall <= 0 {
                streak += done
            } else if streak + done > 0, freezesLeft >= shortfall {
                // One freeze covers one missing check-off: three a week with one done needs two.
                // With nothing to protect, or too few freezes for the gap, none is spent.
                freezesLeft -= shortfall
                used += (1...shortfall).map { $0 == 1 ? period.key : "\(period.key)#\($0)" }
                streak += done
            } else {
                streak = 0
            }
        }

        let warning = currentRequired > 0 && currentDone < currentRequired && freezesLeft == 0 && streak > 0
        return StreakStatus(
            count: streak,
            required: currentRequired,
            done: currentDone,
            freezeKeys: used,
            needsFreezeWarning: warning
        )
    }

    /// Returns the coins a check-off would pay, including the streak multiplier.
    public static func projectedCoins(
        challenge: ChallengeItem,
        on date: Date,
        completions: [ChallengeCompletion],
        events: [ChallengeCalendarEvent],
        baseCoins: Int? = nil
    ) -> Int {
        let base = max(baseCoins ?? challenge.rewardCoins, 0)
        guard StreakSettings.isEnabled(for: challenge.id) else { return base }
        let already = completions.contains {
            $0.challengeID == challenge.id && Calendar.current.isDate($0.date, inSameDayAs: date)
        }
        let basis = already
            ? completions
            : completions + [ChallengeCompletion(challengeID: challenge.id, date: date, earnedCoins: 0)]
        let count = status(for: challenge, endingOn: date, completions: basis, events: events).count
        return Int((Double(base) * StreakSettings.multiplier(forStreak: count)).rounded())
    }

    /// Returns the streak freezes left.
    public static func freezeBalance(
        for challenge: ChallengeItem,
        completions: [ChallengeCompletion],
        events: [ChallengeCalendarEvent],
        on date: Date = .now
    ) -> Int {
        guard let state = StreakSettings.state(for: challenge.id), state.enabled else { return 0 }
        let used = status(for: challenge, endingOn: date, completions: completions, events: events).freezeKeys.count
        return max(0, StreakFreeze.startingCount + state.purchased - used)
    }

    /// Stores the periods that used a freeze.
    public static func commitFreezes(
        for challenges: [ChallengeItem],
        completions: [ChallengeCompletion],
        events: [ChallengeCalendarEvent],
        on date: Date = .now
    ) {
        for challenge in challenges where StreakSettings.isEnabled(for: challenge.id) && !challenge.isArchived {
            let keys = status(for: challenge, endingOn: date, completions: completions, events: events).freezeKeys
            StreakSettings.setUsedPeriodKeys(keys, for: challenge.id)
        }
    }

    /// Buys a streak freeze, unless the shop is locked.
    public static func purchaseFreeze(
        challenge: ChallengeItem,
        transactions: [CoinTransaction],
        context: ModelContext
    ) -> Bool {
        guard StreakSettings.isEnabled(for: challenge.id) else { return false }
        let price = StreakSettings.price(for: challenge)
        guard ShopAccess.check(balance: walletBalance(transactions: transactions), price: price) == .open else { return false }
        SimulatedDayLedger.book(CoinTransaction(
            title: "\(Strings.General.streakFreeze): \(challenge.title)",
            amount: -price,
            referenceID: challenge.id
        ), in: context)
        StreakSettings.addPurchasedFreeze(for: challenge.id)
        SimulatedDayLedger.record(.freeze(challengeID: challenge.id))
        try? context.save()
        return true
    }

    /// Checks a challenge off, or takes the check back with its coins.
    public static func toggleCompletion(
        challenge: ChallengeItem,
        date: Date,
        completions: [ChallengeCompletion],
        transactions: [CoinTransaction],
        events: [ChallengeCalendarEvent] = [],
        context: ModelContext
    ) {
        guard !challenge.isReadOnly, challenge.category != .abstinence else { return }
        guard ChallengeCheckoff.allowsHand(
            category: challenge.category,
            linkedWorkouts: WorkoutLinkStore.planIDs(forChallenge: challenge.id).count,
            followsNutrition: ChallengeCheckoff.isAutomatic(challenge.externalIdentifier)
        ) else { return }
        let isNowCompleted: Bool
        let tracked: [ChallengeCompletion]
        if let completion = completions.first(where: {
            $0.challengeID == challenge.id && Calendar.current.isDate($0.date, inSameDayAs: date)
        }) {
            ChallengeTimeStore.setActualMinutes(nil, for: challenge.id)
            transactions.filter { $0.referenceID == completion.id }.forEach { context.delete($0) }
            context.delete(completion)
            tracked = completions.filter { $0.id != completion.id }
            isNowCompleted = false
        } else {
            let earned = projectedCoins(challenge: challenge, on: date, completions: completions, events: events)
            let completion = ChallengeCompletion(challengeID: challenge.id, date: date, earnedCoins: earned)
            SimulatedDayLedger.insert(completion, in: context)
            // The coins carry the day of the check-off, so a training entered later shows on its own day.
            SimulatedDayLedger.book(CoinTransaction(date: date, title: challenge.title, amount: earned, referenceID: completion.id), in: context)
            tracked = completions + [completion]
            isNowCompleted = true
        }
        try? context.save()
        // Freezes are counted up to today, not up to the checked day: a check-off on an earlier day may
        // close a gap (its freeze comes back) and must not cut the stored list of later freezes short.
        commitFreezes(for: [challenge], completions: tracked, events: events, on: max(date, AppClock.now))
        if ChallengeTimeRules.allowsTime(challenge.category) {
            ChallengeTimeService.resize(context: context, completions: tracked)
        }
        if let externalIdentifier = challenge.externalIdentifier {
            Task {
                await EventKitSyncService.setReminderCompletion(
                    externalIdentifier: externalIdentifier,
                    isCompleted: isNowCompleted
                )
            }
        }
    }

    /// Marks a challenge done for that day and awards coins once. Does nothing when it is already done.
    @discardableResult
    public static func markCompletedIfNeeded(
        challenge: ChallengeItem,
        date: Date,
        completions: [ChallengeCompletion],
        events: [ChallengeCalendarEvent] = [],
        context: ModelContext,
        baseCoins: Int? = nil
    ) -> Bool {
        guard !challenge.isArchived, challenge.category != .abstinence else { return false }
        guard !isCompleted(challenge, on: date, completions: completions) else { return false }
        let earned = projectedCoins(
            challenge: challenge,
            on: date,
            completions: completions,
            events: events,
            baseCoins: baseCoins
        )
        let completion = ChallengeCompletion(challengeID: challenge.id, date: date, earnedCoins: earned)
        SimulatedDayLedger.insert(completion, in: context)
        // The coins carry the day of the check-off, so a training entered later shows on its own day.
        SimulatedDayLedger.book(CoinTransaction(date: date, title: challenge.title, amount: earned, referenceID: completion.id), in: context)
        try? context.save()
        commitFreezes(for: [challenge], completions: completions + [completion], events: events, on: date)
        if ChallengeTimeRules.allowsTime(challenge.category) {
            ChallengeTimeService.resize(context: context, completions: completions + [completion])
        }
        if let externalIdentifier = challenge.externalIdentifier {
            Task {
                await EventKitSyncService.setReminderCompletion(
                    externalIdentifier: externalIdentifier,
                    isCompleted: true
                )
            }
        }
        return true
    }

    /// One streak period.
    private struct StreakPeriod {
        let key: String
        let start: Date
        let end: Date
    }

    /// The length of a streak period.
    private enum PeriodKind {
        case day, week, month, year
    }

    /// The calendar events that schedule a challenge.
    private struct EventSchedule {
        var usesCalendar: Bool
        var events: [ChallengeCalendarEvent]
    }

    /// Maps a recurrence to its period length.
    private static func periodKind(for recurrence: ChallengeRecurrence) -> PeriodKind? {
        switch recurrence {
        case .daily: return .day
        case .weekly: return .week
        case .monthly: return .month
        case .yearly: return .year
        case .none, .irregular: return nil
        }
    }

    /// Finds the events that schedule a challenge.
    private static func scheduleEvents(for challenge: ChallengeItem, events: [ChallengeCalendarEvent]) -> EventSchedule {
        // The link checks come first: they compare IDs, while the reminder check reads a string.
        let own = events.filter { $0.linkedChallengeID == challenge.id && !$0.isReminderSuggestion }
        if !own.isEmpty { return EventSchedule(usesCalendar: true, events: own) }
        let memberships = challenge.groupIDs
        if !memberships.isEmpty {
            let grouped = events.filter {
                guard $0.linkedChallengeID == nil, let groupID = $0.linkedChallengeGroupID,
                      memberships.contains(groupID) else {
                    return false
                }
                return !$0.isReminderSuggestion
            }
            if !grouped.isEmpty { return EventSchedule(usesCalendar: true, events: grouped) }
        }
        return EventSchedule(usesCalendar: false, events: [])
    }

    /// Lists the periods between two dates.
    private static func periods(from origin: Date, through horizon: Date, kind: PeriodKind, calendar: Calendar) -> [StreakPeriod] {
        var start = periodStart(origin, kind: kind, calendar: calendar)
        let last = periodStart(horizon, kind: kind, calendar: calendar)
        var result: [StreakPeriod] = []
        var guardCount = 0
        while start <= last && guardCount < 4000 {
            let end = periodEnd(start, kind: kind, calendar: calendar)
            result.append(StreakPeriod(key: periodKey(start, kind: kind, calendar: calendar), start: start, end: end))
            guard end > start else { break }
            start = end
            guardCount += 1
        }
        return result
    }

    /// Returns how many completions a period requires.
    ///
    /// Paused days need nothing. A period that asks for one check-off in a whole week, month, or
    /// year needs nothing once a pause touches it, since the free days may have been the planned ones.
    private static func quota(
        challenge: ChallengeItem,
        period: StreakPeriod,
        kind: PeriodKind,
        schedule: EventSchedule,
        interval: Int,
        rangeStart: Date,
        rangeEnd: Date?,
        pauses: [ChallengePause],
        weeklyGoal: Int?,
        calendar: Calendar
    ) -> Int {
        let clippedEnd = rangeEnd.map { min(period.end, $0) } ?? period.end
        guard period.start < clippedEnd else { return 0 }
        let isPaused = { (day: Date) in pauses.contains { $0.contains(day, calendar: calendar) } }
        if let weeklyGoal {
            guard weekIsScheduled(period.start, rangeStart: rangeStart, interval: interval, calendar: calendar) else { return 0 }
            let openDays = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: period.start) }
                .filter { $0 >= rangeStart && $0 < clippedEnd && !isPaused($0) }
            // A goal typed by hand counts on any day; one read from weekdays only on those days.
            let weekdays = WeeklyTarget.manual(for: challenge.id) == nil ? challenge.weekdaySet : []
            return WeeklyTarget.quota(target: weeklyGoal, openDays: openDays, weekdays: weekdays, calendar: calendar)
        }
        if schedule.usesCalendar {
            return schedule.events.filter { event in
                event.startDate >= period.start && event.startDate < clippedEnd && !isPaused(event.startDate)
            }.count
        }
        let touchesPause = pauses.contains { $0.overlaps(from: period.start, to: clippedEnd, calendar: calendar) }
        switch kind {
        case .day:
            guard period.start >= rangeStart, period.start < clippedEnd, !isPaused(period.start) else { return 0 }
            let distance = calendar.dateComponents([.day], from: rangeStart, to: period.start).day ?? 0
            return distance >= 0 && distance.isMultiple(of: interval) ? 1 : 0
        case .week:
            guard weekIsScheduled(period.start, rangeStart: rangeStart, interval: interval, calendar: calendar) else { return 0 }
            if challenge.weekdaySet.isEmpty {
                return period.start < clippedEnd && period.end > rangeStart && !touchesPause ? 1 : 0
            }
            return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: period.start) }.filter { day in
                day >= rangeStart && day < clippedEnd && !isPaused(day)
                    && challenge.weekdaySet.contains(calendar.component(.weekday, from: day))
            }.count
        case .month:
            guard monthIsScheduled(period.start, rangeStart: rangeStart, interval: interval, calendar: calendar) else { return 0 }
            return period.end > rangeStart && period.start < clippedEnd && !touchesPause ? 1 : 0
        case .year:
            guard yearIsScheduled(period.start, rangeStart: rangeStart, interval: interval, calendar: calendar) else { return 0 }
            return period.end > rangeStart && period.start < clippedEnd && !touchesPause ? 1 : 0
        }
    }

    /// The fixed goal of a weekly challenge, typed or read from its schedule; nil keeps the
    /// weekday rule of an unlinked challenge.
    private static func weeklyGoal(for challenge: ChallengeItem, schedule: EventSchedule) -> Int? {
        if let manual = WeeklyTarget.manual(for: challenge.id) { return manual }
        guard schedule.usesCalendar else { return nil }
        return WeeklyTarget.automatic(weekdays: challenge.weekdaySet, eventDates: schedule.events.map(\.startDate)) ?? 1
    }

    /// Says whether the interval includes this week.
    private static func weekIsScheduled(_ weekStart: Date, rangeStart: Date, interval: Int, calendar: Calendar) -> Bool {
        let origin = periodStart(rangeStart, kind: .week, calendar: calendar)
        let days = calendar.dateComponents([.day], from: origin, to: weekStart).day ?? 0
        let weeks = days / 7
        return weeks >= 0 && weeks.isMultiple(of: interval)
    }

    /// Says whether the interval includes this month.
    private static func monthIsScheduled(_ monthStart: Date, rangeStart: Date, interval: Int, calendar: Calendar) -> Bool {
        let start = calendar.dateComponents([.year, .month], from: rangeStart)
        let month = calendar.dateComponents([.year, .month], from: monthStart)
        let delta = ((month.year ?? 0) - (start.year ?? 0)) * 12 + ((month.month ?? 0) - (start.month ?? 0))
        return delta >= 0 && delta.isMultiple(of: interval)
    }

    /// Says whether the interval includes this year.
    private static func yearIsScheduled(_ yearStart: Date, rangeStart: Date, interval: Int, calendar: Calendar) -> Bool {
        let delta = calendar.component(.year, from: yearStart) - calendar.component(.year, from: rangeStart)
        return delta >= 0 && delta.isMultiple(of: interval)
    }

    /// Returns the start of a period.
    private static func periodStart(_ date: Date, kind: PeriodKind, calendar: Calendar) -> Date {
        let day = calendar.startOfDay(for: date)
        switch kind {
        case .day:
            return day
        case .week:
            let weekday = calendar.component(.weekday, from: day)
            let shift = weekday == 1 ? -6 : 2 - weekday
            return calendar.date(byAdding: .day, value: shift, to: day) ?? day
        case .month:
            let components = calendar.dateComponents([.year, .month], from: day)
            return calendar.date(from: components) ?? day
        case .year:
            let components = calendar.dateComponents([.year], from: day)
            return calendar.date(from: components) ?? day
        }
    }

    /// Returns the end of a period.
    private static func periodEnd(_ start: Date, kind: PeriodKind, calendar: Calendar) -> Date {
        switch kind {
        case .day:
            return calendar.date(byAdding: .day, value: 1, to: start) ?? start
        case .week:
            return calendar.date(byAdding: .day, value: 7, to: start) ?? start
        case .month:
            return calendar.date(byAdding: .month, value: 1, to: start) ?? start
        case .year:
            return calendar.date(byAdding: .year, value: 1, to: start) ?? start
        }
    }

    /// Builds the key of a period.
    private static func periodKey(_ start: Date, kind: PeriodKind, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: start)
        let year = components.year ?? 0
        let month = components.month ?? 0
        let day = components.day ?? 0
        switch kind {
        case .day, .week:
            return "\(kind == .day ? "d" : "w"):\(String(format: "%04d-%02d-%02d", year, month, day))"
        case .month:
            return String(format: "m:%04d-%02d", year, month)
        case .year:
            return String(format: "y:%04d", year)
        }
    }

    /// Sums the wallet.
    public static func walletBalance(transactions: [CoinTransaction]) -> Int {
        transactions.reduce(0) { $0 + $1.amount }
    }

    /// The coins a purchase costs: the fixed price, or the price of the chosen time for a reward bought by time.
    public static func rewardPrice(_ reward: RewardItem, minutes: Int?) -> Int {
        guard let curve = TimedRewardStore.curve(for: reward.id), let minutes else { return reward.price }
        return TimedRewardPricing.price(minutes: minutes, pricePerHour: reward.price, curve: curve)
    }

    /// The title a purchase keeps: the reward's title, with the chosen time for a reward bought by time.
    private static func rewardTitle(_ reward: RewardItem, minutes: Int?) -> String {
        guard TimedRewardStore.curve(for: reward.id) != nil, let minutes else { return reward.title }
        return Strings.Challenges.timedRewardTitle(reward.title, ChallengeTimeRules.durationText(minutes))
    }

    /// Buys a reward, unless the shop is locked.
    ///
    /// - Parameters:
    ///   - reward: The reward to buy.
    ///   - minutes: The chosen time of a reward bought by time; ignored for a fixed price.
    ///   - transactions: All coin bookings, to check the wallet.
    ///   - context: The context the purchase and its booking go into.
    /// - Returns: Whether the reward was bought.
    public static func purchase(
        reward: RewardItem,
        minutes: Int? = nil,
        transactions: [CoinTransaction],
        context: ModelContext
    ) -> Bool {
        let price = rewardPrice(reward, minutes: minutes)
        guard ShopAccess.check(balance: walletBalance(transactions: transactions), price: price) == .open else { return false }
        // An abstinence's limit keeps exceptions rare; the shop shows the button as used up.
        guard AbstinenceExceptionLimit.remaining(forReward: reward.id) != 0 else { return false }
        let title = rewardTitle(reward, minutes: minutes)
        let purchase = RewardPurchase(rewardID: reward.id, title: title, price: price)
        context.insert(purchase)
        SimulatedDayLedger.record(.purchase(id: purchase.id, rewardID: reward.id, rewardWasActive: reward.isActive))
        SimulatedDayLedger.book(CoinTransaction(title: title, amount: -price, referenceID: purchase.id), in: context)
        if !RewardPolicyStore.allowsMultiplePurchases(for: reward.id) {
            reward.isActive = false
        }
        if let challengeID = AbstinenceSettings.rewardLink(for: reward.id) {
            let exception = AbstinenceException(id: UUID(), date: AppClock.now, rewardID: reward.id, rewardTitle: reward.title)
            AbstinenceSettings.recordException(exception, for: challengeID)
            SimulatedDayLedger.record(.exception(challengeID: challengeID, id: exception.id))
        }
        try? context.save()
        return true
    }

    /// Lists the days of a calendar view.
    public static func days(for mode: ChallengeCalendarViewMode, around selectedDate: Date) -> [Date] {
        let calendar = Calendar.current
        switch mode {
        case .day:
            return [calendar.startOfDay(for: selectedDate)]
        case .week:
            let weekday = calendar.component(.weekday, from: selectedDate)
            let daysFromMonday = weekday == 1 ? 6 : weekday - 2
            let monday = calendar.date(byAdding: .day, value: -daysFromMonday, to: calendar.startOfDay(for: selectedDate))!
            return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: monday) }
        case .month:
            let components = calendar.dateComponents([.year, .month], from: selectedDate)
            let first = calendar.date(from: components)!
            let range = calendar.range(of: .day, in: .month, for: first)!
            return range.compactMap { day in
                calendar.date(byAdding: .day, value: day - 1, to: first)
            }
        }
    }
}

/// A timed challenge on an event asks for the real minutes before it is marked done.
@MainActor
public enum ChallengeFinish {
    /// Suggests the actual minutes when a time slot finishes.
    public static func suggestedMinutes(
        challenge: ChallengeItem,
        on date: Date,
        completions: [ChallengeCompletion],
        events: [ChallengeCalendarEvent]
    ) -> Int? {
        let completing = !ChallengeService.isCompleted(challenge, on: date, completions: completions)
        let minutes = ChallengeTimeStore.minutes(for: challenge.id) ?? 0
        let linked = ChallengeTimeStore.eventID(containing: challenge.id) != nil
            || events.contains { !$0.isReminderSuggestion && $0.linkedChallengeID == challenge.id }
        guard ChallengeTimeRules.allowsTime(challenge.category),
              ChallengeTimeRules.asksForActualDuration(
                hasEstimate: minutes > 0,
                linkedToEvent: linked,
                completing: completing
              )
        else { return nil }
        return minutes
    }

    /// Stores the actual minutes and checks the challenge off.
    public static func commit(
        challenge: ChallengeItem,
        date: Date,
        actualMinutes: Int?,
        completions: [ChallengeCompletion],
        transactions: [CoinTransaction],
        events: [ChallengeCalendarEvent],
        context: ModelContext
    ) {
        let completing = !ChallengeService.isCompleted(challenge, on: date, completions: completions)
        if completing, let actualMinutes, actualMinutes > 0 {
            ChallengeTimeStore.setActualMinutes(actualMinutes, for: challenge.id)
        }
        ChallengeService.toggleCompletion(
            challenge: challenge,
            date: date,
            completions: completions,
            transactions: transactions,
            events: events,
            context: context
        )
    }
}

/// Two or more challenges on one event share its group. A later link joins the same group.
@MainActor
public enum EventGroupSync {
    /// Places challenges on an event and forms its group.
    public static func join(
        event: ChallengeCalendarEvent,
        challengeIDs: [UUID],
        context: ModelContext
    ) -> UUID? {
        let ids = challengeIDs.reduce(into: [UUID]()) { result, id in
            if !result.contains(id) { result.append(id) }
        }
        guard EventChallengeLink.makesGroup(count: ids.count) else { return nil }
        let name = EventGroupName.title(event: event.title, day: AppDate.numeric(event.startDate))
        let stored = (try? context.fetch(FetchDescriptor<ChallengeGroup>())) ?? []
        let group = stored.first { $0.id == event.linkedChallengeGroupID }
            ?? stored.first { $0.title == name }
            ?? ChallengeGroup(title: name, startDate: event.startDate)
        group.title = name
        group.startDate = event.startDate
        if group.modelContext == nil { context.insert(group) }
        let people = (try? context.fetch(FetchDescriptor<ChallengeItem>())) ?? []
        for challenge in people where ids.contains(challenge.id) {
            var membership = challenge.groupIDs
            if !membership.contains(group.id) { membership.append(group.id) }
            challenge.groupIDs = membership
        }
        return group.id
    }

    /// Links a challenge to an event, if its category allows that.
    public static func place(_ challenge: ChallengeItem, on event: ChallengeCalendarEvent) {
        guard challenge.category != .abstinence else { return }
        let placed = EventChallengeLink.placement(
            eventStart: event.startDate,
            recurrence: challenge.recurrence,
            weekdays: challenge.weekdaySet,
            end: challenge.endDate
        )
        challenge.startDate = placed.start
        challenge.weekdaySet = placed.weekdays
        challenge.endDate = placed.end
    }
}

/// Empties the wallet for testing in the developer mode.
@MainActor
public enum WalletReset {
    /// Deletes every coin booking, so the history is empty and the balance is zero.
    ///
    /// Check-offs, purchases, levels, and milestones stay; their coins are not booked again.
    /// - Returns: How many bookings were removed.
    @discardableResult
    public static func clear(context: ModelContext) -> Int {
        let all = (try? context.fetch(FetchDescriptor<CoinTransaction>())) ?? []
        all.forEach(context.delete)
        try? context.save()
        return all.count
    }
}
