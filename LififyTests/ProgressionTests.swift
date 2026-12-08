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
                AbstinenceSettings.setDifficulty(.easy, for: quit.id)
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
                #expect(MilestoneStore.earnedXP() == MilestoneRules.xp(stepIndex: 0, difficulty: .medium) + MilestoneRules.xp(stepIndex: 1, difficulty: .medium))

                let grown = MilestoneValues(depotCents: 5_000_000, workouts: 0, checkOffs: 0, streak: 0)
                #expect(MilestoneStore.settle(values: grown, context: store.context).map(\.1) == [5_000_000])
                let paid = try store.context.fetch(FetchDescriptor<CoinTransaction>())
                #expect(paid.map(\.amount) == [MilestoneRules.coins(stepIndex: 2, difficulty: .medium)])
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

        @Test func builtInsAppearWhenTheirDataExistsAndStayHidden() async throws {
            try await withTestStore { _ in
                MilestoneStore.ensureBuiltIns(available: [.workouts, .checkOffs, .streak])
                #expect(Set(MilestoneStore.all().map(\.kind)) == [.workouts, .checkOffs, .streak])
                MilestoneStore.ensureBuiltIns(available: [.workouts, .checkOffs, .streak, .depotValue, .steps])
                #expect(MilestoneStore.all().count == 5)
                let depot = try #require(MilestoneStore.all().first { $0.kind == .depotValue })
                MilestoneStore.setHidden(true, for: depot.id)
                MilestoneStore.ensureBuiltIns(available: [.depotValue])
                #expect(MilestoneStore.all().count == 5)
                #expect(!MilestoneStore.visible(available: [.depotValue, .workouts]).contains { $0.kind == .depotValue })
                // Without a depot the depot ladder is not shown, even when not hidden.
                MilestoneStore.setHidden(false, for: depot.id)
                #expect(!MilestoneStore.visible(available: [.workouts]).contains { $0.kind == .depotValue })
            }
        }

        @Test func anOwnMilestoneFillsFromItsValueAndDifficultyScalesRewards() async throws {
            try await withTestStore { store in
                var books = MilestoneLadder(kind: .custom, thresholds: [10, 25], difficulty: .hard, name: "Bücher", unit: "Bücher", ownValue: 0)
                MilestoneStore.save(books)
                let none = MilestoneValues(depotCents: 0, workouts: 0, checkOffs: 0, streak: 0)
                #expect(MilestoneStore.settle(values: none, context: store.context).isEmpty)
                books.ownValue = 12
                MilestoneStore.save(books)
                #expect(MilestoneStore.settle(values: none, context: store.context).map(\.1) == [10])
                let paid = try store.context.fetch(FetchDescriptor<CoinTransaction>())
                #expect(paid.map(\.amount) == [MilestoneRules.coins(stepIndex: 0, difficulty: .hard)])
                #expect(MilestoneRules.xp(stepIndex: 0, difficulty: .hard) == 200)
                #expect(MilestoneFormat.value(25, ladder: books) == "25 Bücher")
                MilestoneBonus.set(3, for: .hard)
                #expect(MilestoneRules.xp(stepIndex: 0, difficulty: .hard) == 300)
                #expect(MilestoneBonus.abstinenceCoins(.day30, .medium) == 300)
            }
        }
    }
}

