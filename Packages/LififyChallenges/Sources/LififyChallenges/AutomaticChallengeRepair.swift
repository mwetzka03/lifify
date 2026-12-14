import Foundation
import LififyCore
import SwiftData

/// Mends automatic challenges (steps, calories) that lost their mark.
///
/// Saving such a challenge with "Save to Apple Reminders" on replaced its mark (such as
/// "health:steps") with the reminder's ID, so the app no longer found it and made a second one.
/// The repair gives the mark back to the original challenge, which holds the history, moves any
/// check-offs of the new copy onto it, and deletes the copy.
@MainActor
public enum AutomaticChallengeRepair {
    /// Restores one automatic challenge.
    ///
    /// - Parameters:
    ///   - mark: The automatic mark, such as "health:steps".
    ///   - titles: Further titles the automatic challenge can have, beside the copy's own.
    ///   - context: The database context.
    /// - Returns: Whether a duplicate was merged.
    @discardableResult
    public static func restore(mark: String, titles: Set<String> = [], context: ModelContext) -> Bool {
        let challenges = (try? context.fetch(FetchDescriptor<ChallengeItem>())) ?? []
        guard let copy = challenges.first(where: { $0.externalIdentifier == mark }) else { return false }
        let titles = titles.union([copy.title])
        guard let original = challenges
                .filter({ $0.id != copy.id && !$0.isArchived && titles.contains($0.title)
                    && ($0.externalIdentifier ?? "").hasPrefix("reminder:") && $0.createdAt < copy.createdAt })
                .min(by: { $0.createdAt < $1.createdAt })
        else { return false }
        moveCompletions(from: copy, to: original, context: context)
        original.externalIdentifier = mark
        original.title = copy.title
        StreakSettings.remove(for: copy.id)
        ReminderSyncPreference.set(false, for: original.id)
        context.delete(copy)
        try? context.save()
        return true
    }

    /// Moves the copy's check-offs to the original, except on days the original already has one.
    private static func moveCompletions(from copy: ChallengeItem, to original: ChallengeItem, context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<ChallengeCompletion>())) ?? []
        let calendar = Calendar.current
        let originalDays = Set(all.filter { $0.challengeID == original.id }.map { calendar.startOfDay(for: $0.date) })
        for completion in all where completion.challengeID == copy.id {
            if originalDays.contains(calendar.startOfDay(for: completion.date)) {
                // The original already counts that day; the copy's coins for it go with it.
                let coins = (try? context.fetch(FetchDescriptor<CoinTransaction>())) ?? []
                coins.filter { $0.referenceID == completion.id }.forEach(context.delete)
                context.delete(completion)
            } else {
                completion.challengeID = original.id
            }
        }
    }
}
