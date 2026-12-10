import Foundation
import LififyChallenges
import LififyCore
import SwiftData
import LififyFinance
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Walking and depot badges: their ladders, that they stay once earned, and that a backup keeps them.
    @Suite("Badges")
    @MainActor
    struct StepBadgeTests {
        @Test func badgesClimbInOrderAndNameTheStepLadders() {
            for scope in StepBadgeScope.allCases {
                let steps = StepBadges.thresholds(scope)
                #expect(steps == steps.sorted())
                #expect(Set(steps).count == steps.count)
            }
            #expect(StepBadges.thresholds(.month).first == 30_000)
            #expect(StepBadges.thresholds(.year).first == StepBadges.thresholds(.month).last)
            #expect(StepBadges.thresholds(.total).last == 512_000_000)
            #expect(Set(StepBadges.all.map(\.id)).count == StepBadges.all.count)
            #expect(MilestoneBadges.badge(kind: .stepsMonth, threshold: 60_000)?.name == StepBadges.badge(.month, steps: 60_000)?.name)
            #expect(MilestoneBadges.badge(kind: .workouts, threshold: 100) == nil)
        }

        @Test func aBadgeStaysWhenTheMonthStartsAgain() async throws {
            try await withTestStore { _ in
                let december = date(2026, 12, 20)
                let walked = MilestoneValues(depotCents: 0, workouts: 0, checkOffs: 0, streak: 0, steps: 6_000_000, monthSteps: 70_000, yearSteps: 600_000, now: december)
                let fresh = StepBadgeStore.record(values: walked, now: december)
                #expect(fresh.map(\.id) == ["month-30000", "month-60000", "year-500000", "total-5000000"])
                let january = date(2027, 1, 2)
                let newMonth = MilestoneValues(depotCents: 0, workouts: 0, checkOffs: 0, streak: 0, steps: 6_010_000, monthSteps: 10_000, yearSteps: 10_000, now: january)
                #expect(StepBadgeStore.record(values: newMonth, now: january).isEmpty)
                let earned = StepBadgeStore.earned()
                #expect(earned.count == 4)
                #expect(earned["month-60000"].map { Calendar.current.isDate($0, inSameDayAs: december) } == true)
                #expect(StepBadgeStore.highest()?.id == "total-5000000")
            }
        }

        @Test func oldStepLaddersMoveOnceToTheBadgeSteps() async throws {
            try await withTestStore { _ in
                var total = MilestoneLadder(kind: .steps)
                total.stepSize = 5_000_000
                var month = MilestoneLadder(kind: .stepsMonth)
                month.thresholds = [150_000, 200_000]
                MilestoneStore.save(total)
                MilestoneStore.save(month)
                MilestoneStore.ensureBuiltIns(available: [])
                let stored = MilestoneStore.all()
                #expect(stored.first { $0.kind == .steps }?.stepSize == nil)
                #expect(stored.first { $0.kind == .steps }?.thresholds == StepBadges.thresholds(.total))
                #expect(stored.first { $0.kind == .stepsMonth }?.thresholds == StepBadges.thresholds(.month))
                #expect(LinkKind.challengeRecords.contains(.stepBadges))
            }
        }

        @Test func theDepotLadderFollowsItsBadgesAndKeepsReachedSteps() async throws {
            try await withTestStore { store in
                LinkTable.set(.levelRewarded, key: "milestones", value: "1")
                var depot = MilestoneLadder(kind: .depotValue)
                depot.thresholds = [1_000_000, 2_000_000, 3_000_000, 4_000_000, 5_000_000, 6_000_000, 7_000_000]
                MilestoneStore.save(depot)
                let value = MilestoneValues(depotCents: 6_500_000, workouts: 0, checkOffs: 0, streak: 0)
                #expect(MilestoneStore.settle(values: value, context: store.context).count == 6)
                let xp = MilestoneStore.earnedXP()
                MilestoneStore.ensureBuiltIns(available: [.depotValue])
                let moved = try #require(MilestoneStore.all().first { $0.kind == .depotValue })
                // 60,000 € has no badge but was reached, so it stays and keeps its XP.
                #expect(moved.thresholds == (DepotBadges.thresholds + [6_000_000]).sorted())
                #expect(!moved.thresholds.contains(7_000_000))
                #expect(MilestoneStore.earnedXP() == xp)
                #expect(DepotBadges.earned().count == 5)
                #expect(DepotBadges.highest()?.threshold == 5_000_000)
                #expect(MilestoneBadges.badge(kind: .depotValue, threshold: 100_000_000)?.id == "depot-100000000")
            }
        }

        @Test func healthLaddersReadTrainingsThenAllStepsThenMonthAndYear() async throws {
            try await withTestStore { _ in
                for kind in [MilestoneKind.stepsYear, .stepsMonth, .steps, .workouts] {
                    MilestoneStore.save(MilestoneLadder(kind: kind))
                }
                let kinds = MilestoneStore.visible(available: [.stepsYear, .stepsMonth, .steps, .workouts]).map(\.kind)
                #expect(kinds == [.workouts, .steps, .stepsMonth, .stepsYear])
            }
        }

        @Test func newDepotAndWalkingBadgesQueueOneAfterTheOther() async throws {
            try await withTestStore { _ in
                let depot = MilestoneLadder(kind: .depotValue)
                let month = MilestoneLadder(kind: .stepsMonth)
                let walked = MilestoneValues(depotCents: 0, workouts: 0, checkOffs: 0, streak: 0, monthSteps: 35_000)
                let fresh = StepBadgeStore.record(values: walked)
                // The month ladder's 30,000 comes again next month, but only the first time is a badge.
                let earned = BadgeCelebration.earned(
                    reachedSteps: [(depot, 2_000_000), (depot, 1_000_000), (depot, 1_500_000), (month, 30_000)],
                    freshStepBadges: fresh
                )
                #expect(earned.map { $0.id } == ["depot-1000000", "depot-2000000", "month-30000"])
                #expect(BadgeCelebration.earned(reachedSteps: [(month, 30_000)], freshStepBadges: []).isEmpty)
                let queue = BadgeCelebration()
                queue.announce(earned)
                #expect(queue.current?.id == "depot-1000000")
                queue.dismiss()
                queue.dismiss()
                #expect(queue.current?.id == "month-30000")
                queue.dismiss()
                queue.dismiss()
                #expect(queue.current == nil)
            }
        }

        @Test func aSavingsPlanSyncWithoutChangesLeavesTheStoreClean() async throws {
            try await withTestStore { store in
                SavingsPlanStore.upsert(SavingsPlanRecord(
                    id: UUID(), isin: "IE00B4L5Y983", name: "World", amountCents: 10_000, cadenceRaw: Cadence.monthly.rawValue,
                    checkingAccountID: UUID(), portfolioAccountID: UUID(),
                    lastExecution: date(2026, 3, 2), historyThrough: date(2026, 3, 2), active: true
                ))
                SavingsPlanFixedCosts.sync(context: store.context)
                try #expect(store.context.fetch(FetchDescriptor<FixedCost>()).count == 1)
                // Rewriting equal values used to save after every visit, which woke the widget,
                // alert, and list refreshes each time.
                let saves = SaveCounter(context: store.context)
                SavingsPlanFixedCosts.sync(context: store.context)
                #expect(saves.count == 0)
                #expect(!store.context.hasChanges)
            }
        }
    }
}

/// Counts the saves of one context while it lives. Saves arrive on the thread of the test, so
/// the counter needs no lock.
private final class SaveCounter: @unchecked Sendable {
    private(set) var count = 0
    private var token: NSObjectProtocol?

    init(context: ModelContext) {
        token = NotificationCenter.default.addObserver(forName: ModelContext.didSave, object: context, queue: nil) { [weak self] _ in
            self?.count += 1
        }
    }

    deinit {
        if let token { NotificationCenter.default.removeObserver(token) }
    }
}
