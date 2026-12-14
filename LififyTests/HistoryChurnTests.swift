import Foundation
import LififyChallenges
import LififyCore
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Writes that change nothing must not reach the persistent history, because the main thread
    /// works through that history after every save and a long one slowed the start.
    @Suite("Persistent history churn")
    @MainActor
    struct HistoryChurnTests {
        /// The number of changes in the history so far.
        @available(iOS 18, *)
        private func changeCount(_ store: TestStore) throws -> Int {
            let context = ModelContext(store.container)
            return try context.fetchHistory(HistoryDescriptor<DefaultHistoryTransaction>()).reduce(0) { $0 + $1.changes.count }
        }

        @Test func changingOneLinkWritesOnlyThatRow() async throws {
            guard #available(iOS 18, *) else { return }
            try await withTestStore { store in
                LinkTable.replace(.icon, with: ["a": "1", "b": "2", "c": "3", "d": "4"])
                let before = try changeCount(store)
                LinkTable.set(.icon, key: "b", value: "9")
                #expect(try changeCount(store) - before == 1)
                LinkTable.set(.icon, key: "b", value: "9")
                #expect(try changeCount(store) - before == 1)
            }
        }

        @Test func trainingLinksAreNotRewrittenWithoutAChange() async throws {
            guard #available(iOS 18, *) else { return }
            try await withTestStore { store in
                let plan = UUID()
                let challenges = [UUID(), UUID(), UUID()]
                WorkoutLinkStore.setChallenges(Set(challenges), for: plan)
                let before = try changeCount(store)
                WorkoutLinkStore.setChallenges(Set(challenges), for: plan)
                #expect(try changeCount(store) == before)
                WorkoutLinkStore.link(planID: plan, eventID: UUID(), managed: false)
                #expect(try changeCount(store) - before == 1)
                #expect(WorkoutLinkStore.planIDs(forChallenge: challenges[0]) == [plan])
            }
        }

        @Test func anEqualValueIsNotAssigned() {
            final class Box { var value = 1 }
            let box = Box()
            #expect(!assignIfChanged(box, \.value, 1))
            #expect(assignIfChanged(box, \.value, 2))
            #expect(box.value == 2)
        }
    }
}

extension LififyRuleTests.HistoryChurnTests {
    @Test func anUnchangedRecurrenceIsNotWrittenAgain() async throws {
        guard #available(iOS 18, *) else { return }
        try await withTestStore { store in
            let rule = ReminderRecurrenceMetadata(recurrence: .weekly, interval: 1, weekdays: [1, 3, 5, 7], endDate: nil)
            EventRecurrenceStore.set(rule, for: "event")
            let context = ModelContext(store.container)
            let count = { try context.fetchHistory(HistoryDescriptor<DefaultHistoryTransaction>()).reduce(0) { $0 + $1.changes.count } }
            let before = try count()
            EventRecurrenceStore.set(ReminderRecurrenceMetadata(recurrence: .weekly, interval: 1, weekdays: [7, 5, 3, 1], endDate: nil), for: "event")
            #expect(try count() == before)
            #expect(StableJSON.string(["b": 1, "a": 2]) == #"{"a":2,"b":1}"#)
        }
    }
}
