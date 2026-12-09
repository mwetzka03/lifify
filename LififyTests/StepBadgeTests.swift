import Foundation
import LififyChallenges
import LififyCore
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Walking badges: their ladders, that they stay once earned, and that a backup keeps them.
    @Suite("Walking badges")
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
            #expect(MilestoneFormat.stepLabel(60_000, kind: .stepsMonth) == StepBadges.badge(.month, steps: 60_000)?.name)
            #expect(MilestoneFormat.stepLabel(1_234, kind: .workouts) == 1_234.formatted())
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
    }
}
