import Foundation
import LififyChallenges
import LififyCore
import SwiftData

/// The challenge actions.
extension UltronActions {
    func checkChallenge(_ fields: UltronFields) throws -> UltronOutcome {
        let id = try fields.id()
        guard let challenge = all(ChallengeItem.self).first(where: { $0.id == id }) else { throw notFound() }
        guard SiriActions.canCheckOff(challenge) else { throw UltronRejection(message: Strings.General.ultronRefusedCannotCheck) }
        let title = clean(challenge.title)
        if ChallengeService.isCompleted(challenge, on: now, completions: all(ChallengeCompletion.self)) {
            return UltronOutcome(Strings.General.ultronDoneChallengeAlreadyChecked(title))
        }
        _ = SiriActions.checkOff(id: id, context: context, now: now)
        guard ChallengeService.isCompleted(challenge, on: now, completions: all(ChallengeCompletion.self)) else {
            throw UltronRejection(message: Strings.General.ultronRefusedCannotCheck)
        }
        return UltronOutcome(Strings.General.ultronDoneChallengeChecked(title))
    }

    /// A new, plain challenge with the defaults of the form: no streak, medium difficulty, no reminder.
    func addChallenge(_ fields: UltronFields) throws -> UltronOutcome {
        let title = try fields.requiredText("title")
        let category = try choice(fields, "category", [ChallengeCategory.health, .habit, .sport, .todo, .other], default: .other)
        let recurrence = try choice(fields, "recurrence", [ChallengeRecurrence.none, .daily, .weekly, .monthly, .yearly], default: .none)
        let day = try fields.day("date")
        let start = recurrence == .none ? day : (day ?? Calendar.current.startOfDay(for: now))
        let weekdays = recurrence == .weekly ? try weekdaySet(fields, start: start ?? now) : []
        let challenge = ChallengeItem(title: title)
        ChallengeFieldsWriter.apply(
            to: challenge, title: title, details: "", categoryKey: category.rawValue, priority: .medium,
            recurrence: recurrence, startDate: start, endDate: nil, weekdays: weekdays,
            coins: try fields.count("coins", limit: 100_000) ?? ChallengeDifficulty.medium.suggestedCoins,
            weeklyGoal: nil
        )
        context.insert(challenge)
        StreakSettings.setEnabled(false, for: challenge.id)
        ChallengeDifficultyStore.set(.medium, for: challenge.id)
        IconPreferenceStore.set("target", for: challenge.id)
        MilestoneStore.syncChallengeLadder(challengeID: challenge.id, title: title, enabled: recurrence != .none)
        ReminderSyncPreference.set(false, for: challenge.id)
        EventOffer.set(true, for: challenge.id)
        try save()
        if category != .sport { _ = ChallengeTimeService.resize(context: context) }
        return UltronOutcome(Strings.General.ultronDoneChallengeAdded(clean(title)), undo: .deleteChallenge(challenge.id))
    }

    private func choice<T: RawRepresentable>(_ fields: UltronFields, _ key: String, _ allowed: [T], default fallback: T) throws -> T where T.RawValue == String {
        guard let text = try fields.text(key) else { return fallback }
        guard let found = allowed.first(where: { $0.rawValue == text }) else { throw UltronRejection(message: Strings.General.ultronRefusedInvalid(key)) }
        return found
    }

    /// The weekdays from "2,4" (1 = Sunday); the weekday of the start day when none are given.
    private func weekdaySet(_ fields: UltronFields, start: Date) throws -> Set<Int> {
        guard let text = try fields.text("weekdays") else { return [Calendar.current.component(.weekday, from: start)] }
        let numbers = text.split(separator: ",").map { Int($0.trimmingCharacters(in: .whitespaces)) }
        guard !numbers.isEmpty, numbers.allSatisfy({ ($0 ?? 0) >= 1 && ($0 ?? 0) <= 7 }) else {
            throw UltronRejection(message: Strings.General.ultronRefusedInvalid("weekdays"))
        }
        return Set(numbers.compactMap { $0 })
    }
}
