import Foundation
import LififyChallenges
import LififyCore
import SwiftData
import Testing

extension LififyRuleTests {
    /// XP come from effort, levels start easy, ranks mark level steps, milestones pay once.
    @Suite("Levels, ranks, and milestones")
    @MainActor
    struct ProgressionTests {
        @Test func theFirstLevelsAreQuickAndRanksFollowTheLevels() {
            #expect(LevelRules.xpToReach(1) == 0)
            #expect(LevelRules.xpToReach(2) == 20)
            #expect(LevelRules.progress(totalXP: 19).level == 1)
            #expect(LevelRules.progress(totalXP: 20).level == 2)
            #expect(LevelRules.xpToReach(5) < 200)
            #expect((600...700).contains(LevelRules.xpToReach(10)))
            #expect(LevelRules.xpToReach(100) > LevelRules.xpToReach(50) * 3 - 1)
            let progress = LevelRules.progress(totalXP: 100)
            #expect(progress.xpIntoLevel + LevelRules.xpToReach(progress.level) == 100)
            #expect(ExperienceRank.of(level: 4) == .newcomer)
            #expect(ExperienceRank.of(level: 5) == .starter)
            #expect(ExperienceRank.of(level: 99) == .expert)
            #expect(ExperienceRank.next(after: 10) == .pro)
            #expect(LevelRules.coins(for: 5) == 25 + 100)
            #expect(LevelRules.coins(for: 6) == 30)
        }

        @Test func xpFollowPlannedMinutesCategoryAndStreakBonus() async throws {
            try await withTestStore { _ in
                let sport = ChallengeItem(title: "Gym", category: .sport, recurrence: .weekly, rewardCoins: 10)
                let reading = ChallengeItem(title: "Lesen", category: .habit, recurrence: .daily, rewardCoins: 5)
                let steps = ChallengeItem(title: "Schritte", category: .health, recurrence: .daily, externalIdentifier: "health:steps")
                ChallengeTimeStore.setMinutes(200, for: reading.id)
                #expect(ExperienceRules.effort(of: sport) == 40)
                #expect(ExperienceRules.effort(of: reading) == 120)
                #expect(ExperienceRules.effort(of: steps) == ExperienceRules.automaticXP)
                let doubled = ChallengeCompletion(challengeID: sport.id, date: .now, earnedCoins: 20)
                #expect(ExperienceRules.xp(for: doubled, challenge: sport) == 80)
                let plain = ChallengeCompletion(challengeID: reading.id, date: .now, earnedCoins: 5)
                #expect(ExperienceRules.total(challenges: [sport, reading], completions: [doubled, plain]) == 200)
            }
        }

        @Test func abstinenceStepsCountForEveryRun() async throws {
            try await withTestStore { _ in
                let now = date(2026, 3, 18, 12)
                let quit = ChallengeItem(title: "Rauchfrei", category: .abstinence, recurrence: .daily, startDate: now.addingTimeInterval(-2 * 3_600))
                AbstinenceSettings.recordRelapse(AbstinenceRelapse(id: UUID(), date: now.addingTimeInterval(-3 * 3_600), lasted: 25 * 3_600), for: quit.id)
                // The old run reached 1h to 24h (10+15+20+30+50), the running one 1h and 2h (10+15).
                #expect(ExperienceRules.total(challenges: [quit], completions: [], now: now) == 125 + 25)
            }
        }

        @Test func milestonesPayOnceAndOnlyAfterTheFirstCheck() async throws {
            try await withTestStore { store in
                let depot = MilestoneLadder(kind: .depotValue)
                MilestoneStore.save(depot)
                let start = MilestoneValues(depotCents: 2_500_000, workouts: 0, checkOffs: 0, streak: 0)
                #expect(MilestoneStore.settle(values: start, context: store.context).count == 2)
                try #expect(store.context.fetch(FetchDescriptor<CoinTransaction>()).isEmpty)
                #expect(MilestoneStore.earnedXP() == 100 + 250)

                let grown = MilestoneValues(depotCents: 5_000_000, workouts: 0, checkOffs: 0, streak: 0)
                #expect(MilestoneStore.settle(values: grown, context: store.context).map(\.1) == [5_000_000])
                let paid = try store.context.fetch(FetchDescriptor<CoinTransaction>())
                #expect(paid.map(\.amount) == [MilestoneRules.coins(stepIndex: 2)])
                // A falling value keeps what was reached.
                #expect(MilestoneStore.settle(values: start, context: store.context).isEmpty)
                #expect(MilestoneStore.reached(depot).count == 3)
                #expect(LinkKind.challengeRecords.contains(.milestoneReached))
            }
        }

        @Test func levelCoinsStartFromTheFirstCheck() async throws {
            try await withTestStore { store in
                #expect(LevelRewards.settle(LevelRules.progress(totalXP: 700), context: store.context).isEmpty)
                let paid = LevelRewards.settle(LevelRules.progress(totalXP: LevelRules.xpToReach(11)), context: store.context)
                #expect(paid == [11])
                try #expect(store.context.fetch(FetchDescriptor<CoinTransaction>()).map(\.amount) == [LevelRules.coins(for: 11)])
            }
        }

        @Test func everyRankHasItsOwnSymbol() {
            let symbols = ExperienceRank.allCases.map(\.symbol)
            #expect(Set(symbols).count == symbols.count)
        }

        @Test func plannedAbstinenceNoticesBelongOnlyToRunningChallenges() async throws {
            try await withTestStore { _ in
                let now = date(2026, 3, 18, 12)
                let running = ChallengeItem(title: "Rauchfrei", category: .abstinence, recurrence: .daily, startDate: now.addingTimeInterval(-90 * 60))
                let archived = ChallengeItem(title: "Alt", category: .abstinence, recurrence: .daily, startDate: now, isArchived: true)
                let ids = AbstinenceNoticePlan.ids(for: [running, archived], now: now)
                // 1h is past; 2h up to 1 year are still to come.
                #expect(ids.count == AbstinenceMilestone.allCases.count - 1)
                #expect(ids.allSatisfy { $0.hasPrefix(running.id.uuidString) })
                #expect(ids.allSatisfy(AbstinenceNoticePlan.isAbstinenceNotice))
                #expect(!AbstinenceNoticePlan.isAbstinenceNotice("briefing-2026-03-18"))
                // An old run's notice keeps the shape, so it is found and removed.
                #expect(AbstinenceNoticePlan.isAbstinenceNotice("\(running.id.uuidString)|30d|12345.0"))
            }
        }
    }
}

