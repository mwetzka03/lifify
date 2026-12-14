import Foundation
import LififyChallenges
import LififyCore
import SwiftData
import Testing

extension LififyRuleTests {
    /// Automatic challenges that lost their mark to a reminder.
    @Suite("Automatic challenge repair")
    @MainActor
    struct AutomaticChallengeRepairTests {
        @Test func theOriginalGetsItsMarkBackAndTheCopyGoes() async throws {
            try await withTestStore { store in
                let original = ChallengeItem(title: "5.000 Schritte", recurrence: .daily, rewardCoins: 20,
                                             externalIdentifier: "reminder:ABC", createdAt: date(2026, 11, 24))
                let copy = ChallengeItem(title: "5.000 Schritte", recurrence: .daily, rewardCoins: 20,
                                         externalIdentifier: "health:steps", createdAt: date(2026, 12, 14))
                store.context.insert(original)
                store.context.insert(copy)
                store.context.insert(ChallengeCompletion(challengeID: original.id, date: date(2026, 12, 12), earnedCoins: 20))
                store.context.insert(ChallengeCompletion(challengeID: copy.id, date: date(2026, 12, 12), earnedCoins: 20))
                store.context.insert(ChallengeCompletion(challengeID: copy.id, date: date(2026, 12, 13), earnedCoins: 20))
                #expect(AutomaticChallengeRepair.restore(mark: "health:steps", context: store.context))
                let left = try store.context.fetch(FetchDescriptor<ChallengeItem>())
                #expect(left.count == 1)
                #expect(left.first?.id == original.id)
                #expect(left.first?.externalIdentifier == "health:steps")
                let completions = try store.context.fetch(FetchDescriptor<ChallengeCompletion>())
                #expect(completions.count == 2)
                #expect(completions.allSatisfy { $0.challengeID == original.id })
                // Nothing left to mend.
                #expect(!AutomaticChallengeRepair.restore(mark: "health:steps", context: store.context))
            }
        }
    }
}
