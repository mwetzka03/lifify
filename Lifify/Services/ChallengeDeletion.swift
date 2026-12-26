import Foundation
import LififyChallenges
import LififyCore
import SwiftData

/// Deletes a challenge with everything that hangs on it. The challenge list and the undo of an entry from Ultron use it.
@MainActor
enum ChallengeDeletion {
    /// Deletes a challenge with its completions, coins, and links.
    static func delete(_ challenge: ChallengeItem, context: ModelContext) {
        let completions = ((try? context.fetch(FetchDescriptor<ChallengeCompletion>())) ?? []).filter { $0.challengeID == challenge.id }
        let transactions = (try? context.fetch(FetchDescriptor<CoinTransaction>())) ?? []
        let calendarEvents = (try? context.fetch(FetchDescriptor<ChallengeCalendarEvent>())) ?? []
        for completion in completions {
            transactions.filter { $0.referenceID == completion.id }.forEach(context.delete)
            context.delete(completion)
        }
        IconPreferenceStore.remove(for: challenge.id)
        ChallengePinStore.unpin(challenge.id)
        for event in calendarEvents where event.linkedChallengeID == challenge.id {
            event.linkedChallengeID = nil
        }
        ReminderLinkStore.remove(for: challenge.externalIdentifier)
        StreakSettings.remove(for: challenge.id)
        AbstinenceExceptionOffer.set(false, for: challenge, context: context)
        WeeklyTarget.setManual(nil, for: challenge.id)
        AbstinenceExceptionLimit.set(nil, for: challenge.id)
        AbstinenceSettings.remove(for: challenge.id)
        ChallengeTimeStore.removeChallenge(challenge.id)
        MilestoneStore.syncChallengeLadder(challengeID: challenge.id, title: challenge.title, enabled: false)
        LinkTable.set(.challengeDifficulty, key: challenge.id.uuidString, value: nil)
        let challengeID = challenge.id.uuidString
        context.delete(challenge)
        try? context.save()
        Task { await LififyNotifications.cancel(idPrefix: challengeID) }
    }
}
