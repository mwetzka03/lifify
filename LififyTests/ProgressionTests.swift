import Foundation
import LififyChallenges
import LififyCore
import LififyHealth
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
                // XP equal coins: the old run reached 1h to 24h (3+5+10+15+25), the running one 1h and 2h (3+5).
                #expect(ExperienceRules.total(challenges: [quit], completions: [], now: now) == 58 + 8)
            }
        }

        @Test func milestonesPayOnceAndOnlyAfterTheFirstCheck() async throws {
            try await withTestStore { store in
                let depot = MilestoneLadder(kind: .depotValue)
                #expect(depot.thresholds.prefix(10) == [1_000_000, 2_000_000, 3_000_000, 4_000_000, 5_000_000, 6_000_000, 7_000_000, 8_000_000, 9_000_000, 10_000_000])
                #expect(depot.thresholds.dropFirst(10).first == 15_000_000)
                #expect(depot.thresholds.last == 100_000_000)
                MilestoneStore.save(depot)
                let start = MilestoneValues(depotCents: 2_500_000, workouts: 0, checkOffs: 0, streak: 0)
                #expect(MilestoneStore.settle(values: start, context: store.context).count == 2)
                try #expect(store.context.fetch(FetchDescriptor<CoinTransaction>()).isEmpty)
                #expect(MilestoneStore.earnedXP() == MilestoneRules.reward(depot, step: 1_000_000).xp + MilestoneRules.reward(depot, step: 2_000_000).xp)

                let grown = MilestoneValues(depotCents: 5_000_000, workouts: 0, checkOffs: 0, streak: 0)
                #expect(MilestoneStore.settle(values: grown, context: store.context).map(\.1) == [3_000_000, 4_000_000, 5_000_000])
                let paid = try store.context.fetch(FetchDescriptor<CoinTransaction>())
                #expect(paid.count == 3)
                #expect(MilestoneRules.reward(depot, step: 3_000_000).xp > MilestoneRules.reward(depot, step: 3_000_000).coins * 10)
                // A falling value keeps what was reached.
                #expect(MilestoneStore.settle(values: start, context: store.context).isEmpty)
                #expect(MilestoneStore.reached(depot).count == 5)
                #expect(LinkKind.challengeRecords.contains(.milestoneReached))
            }
        }

        @Test func anEndlessDepotLadderMovesToTheTwoPartLadder() async throws {
            try await withTestStore { _ in
                var old = MilestoneLadder(kind: .depotValue)
                old.stepSize = 1_000_000
                old.thresholds = []
                MilestoneStore.save(old)
                MilestoneStore.ensureBuiltIns(available: [.depotValue])
                let moved = try #require(MilestoneStore.all().first { $0.kind == .depotValue })
                #expect(moved.stepSize == nil)
                #expect(moved.thresholds == MilestoneKind.depotValue.defaultThresholds)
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
                #expect(MilestoneRules.xp(stepIndex: 0, difficulty: .hard) == 100)
                #expect(MilestoneFormat.value(25, ladder: books) == "25 Bücher")
                MilestoneBonus.set(3, for: .hard)
                #expect(MilestoneRules.xp(stepIndex: 0, difficulty: .hard) == 150)
                books.focus = .coins
                #expect(MilestoneRules.reward(books, step: 10).coins > MilestoneRules.reward(books, step: 10).xp)
                #expect(MilestoneBonus.abstinenceCoins(.day30, .medium) == 300)
            }
        }

        @Test func stepsGroupByMonthAndYearAndKindsSitInAreas() {
            let months = [
                HealthDayValue(date: date(2025, 11, 1), value: 180_000),
                HealthDayValue(date: date(2025, 12, 1), value: 220_000),
                HealthDayValue(date: date(2026, 1, 1), value: 150_000)
            ]
            #expect(StepStats.bestMonth(months) == 220_000)
            #expect(StepStats.bestYear(months) == 400_000)
            #expect(MilestoneKind.depotValue.area == .finance)
            #expect(MilestoneKind.stepsMonth.area == .health)
            #expect(MilestoneKind.streak.area == .general)
            #expect(MilestoneKind.steps.defaultStepSize == 5_000_000)
            #expect(MilestoneKind.depotValue.defaultStepSize == nil)
        }

        @Test func aTenthOfTheChallengesEarnsDoubleXPEachWeek() async throws {
            #expect(WeeklyBonus.count(forChallenges: 0) == 0)
            #expect(WeeklyBonus.count(forChallenges: 3) == 1)
            #expect(WeeklyBonus.count(forChallenges: 15) == 2)
            #expect(WeeklyBonus.count(forChallenges: 20) == 2)
            #expect(WeeklyBonus.count(forChallenges: 24) == 2)
            #expect(WeeklyBonus.count(forChallenges: 25) == 3)
            try await withTestStore { _ in
                let now = date(2026, 12, 9, 12)
                let reading = ChallengeItem(title: "Lesen", category: .habit, recurrence: .daily, rewardCoins: 5)
                let archived = ChallengeItem(title: "Alt", category: .habit, recurrence: .daily, rewardCoins: 5)
                archived.isArchived = true
                #expect(WeeklyBonus.ensure(challenges: [reading, archived], now: now) == [reading.id])
                #expect(WeeklyBonus.ensure(challenges: [archived], now: now) == [reading.id])
                let thisWeek = ChallengeCompletion(challengeID: reading.id, date: now, earnedCoins: 5)
                let lastWeek = ChallengeCompletion(challengeID: reading.id, date: now.addingTimeInterval(-7 * 86_400), earnedCoins: 5)
                #expect(ExperienceRules.total(challenges: [reading], completions: [thisWeek], now: now) == 30)
                #expect(ExperienceRules.total(challenges: [reading], completions: [lastWeek], now: now) == 15)
            }
        }

        @Test func aRankLevelAnnouncesTheRank() {
            #expect(ProgressionNotices.level(5).title.contains(ExperienceRank.starter.title))
            #expect(!ProgressionNotices.level(6).title.contains(ExperienceRank.starter.title))
            #expect(ProgressionNotices.level(6).body.contains("\(LevelRules.coins(for: 6))"))
        }

        @Test func aTileShowsTheLastReachedStepAndTheNextFive() {
            #expect(MilestoneWindow.indices(count: 4) { $0 < 2 } == 0..<4)
            #expect(MilestoneWindow.indices(count: 19) { $0 < 3 } == 2..<8)
            #expect(MilestoneWindow.indices(count: 19) { _ in false } == 0..<6)
            #expect(MilestoneWindow.indices(count: 19) { $0 < 17 } == 13..<19)
        }
    }
}
