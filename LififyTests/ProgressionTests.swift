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
            #expect(ExperienceRank.of(level: 4) == .bronze)
            #expect(ExperienceRank.of(level: 5) == .silver)
            #expect(ExperienceRank.of(level: 99) == .sapphire)
            #expect(ExperienceRank.of(level: 199) == .diamond)
            #expect(ExperienceRank.next(after: 10) == .platinum)
            #expect(ExperienceRank.tier(of: 1) == 4)
            #expect(ExperienceRank.tier(of: 4) == 1)
            #expect(ExperienceRank.tier(of: 25) == 4)
            #expect(ExperienceRank.tier(of: 32) == 3)
            #expect(ExperienceRank.tier(of: 44) == 1)
            #expect(ExperienceRank.tier(of: 49) == 1)
            #expect(ExperienceRank.tier(of: 200) == nil)
            #expect(ExperienceRank.label(level: 12) == "\(ExperienceRank.gold.title) IV")
            #expect(ExperienceRank.label(level: 250) == ExperienceRank.legend.title)
            #expect(LevelRules.coins(for: 5) == 10 + 40)
            #expect(LevelRules.coins(for: 6) == 12)
        }

        @Test func theCurveIsUnchangedUpToLevelFifty() {
            for level in 1...50 {
                let old = level > 1 ? Int((20 * pow(Double(level - 1), 1.6)).rounded()) : 0
                #expect(LevelRules.xpToReach(level) == old)
            }
            #expect(LevelRules.xpToReach(50) == 10_124)
        }

        @Test func eachStepOfTheCurveContinuesFromItsStartWithASteeperExponent() {
            for (start, exponent) in [(50, 1.7), (100, 1.8), (150, 1.9)] {
                let grown = { (level: Int) in pow(Double(level - 1), exponent) - pow(Double(start - 1), exponent) }
                #expect(LevelRules.xpToReach(start + 1) == LevelRules.xpToReach(start) + Int((20 * grown(start + 1)).rounded()))
                let gapBefore = LevelRules.xpToReach(start) - LevelRules.xpToReach(start - 1)
                let gapAfter = LevelRules.xpToReach(start + 1) - LevelRules.xpToReach(start)
                #expect(gapAfter > gapBefore)
            }
            #expect(LevelRules.xpToReach(100) == 44_570)
            #expect(LevelRules.xpToReach(150) == 129_593)
            #expect(LevelRules.xpToReach(200) == 326_887)
        }

        @Test func everyLevelCostsMoreThanTheOneBeforeUpToTheCap() {
            var previousGap = 0
            for level in 2...999 {
                let gap = LevelRules.xpToReach(level) - LevelRules.xpToReach(level - 1)
                #expect(gap > 0)
                #expect(gap >= previousGap)
                previousGap = gap
            }
            #expect(LevelRules.progress(totalXP: LevelRules.xpToReach(151)).level == 151)
            #expect(LevelRules.progress(totalXP: Int.max / 2).level == 999)
        }

        @Test func xpFollowCoinsAndDifficultyAndFallForRepeats() async throws {
            try await withTestStore { _ in
                let reading = ChallengeItem(title: "Lesen", category: .habit, recurrence: .daily, rewardCoins: 10)
                let once = ChallengeItem(title: "Steuer", category: .todo, recurrence: .none, rewardCoins: 100)
                ChallengeDifficultyStore.set(.hard, for: reading.id)
                ChallengeDifficultyStore.set(.veryHard, for: once.id)
                #expect(ChallengeDifficultyStore.difficulty(for: UUID()) == .medium)
                #expect(ChallengeDifficulty.easy.suggestedCoins == 10)
                #expect(ExperienceRules.xp(of: reading, index: 0) == 8)
                #expect(ExperienceRules.xp(of: reading, index: 35) == 2)
                #expect(ExperienceRules.decay(index: 100, recurring: true) == ExperienceRules.decayFloor)
                #expect(ExperienceRules.xp(of: once, index: 0) == 90)
                for difficulty in ChallengeDifficulty.allCases {
                    #expect(ExperienceRules.xp(coins: difficulty.suggestedCoins, difficulty: difficulty, index: 0, recurring: false) < difficulty.suggestedCoins)
                }
                let first = ChallengeCompletion(challengeID: reading.id, date: date(2026, 3, 1), earnedCoins: 10)
                let second = ChallengeCompletion(challengeID: reading.id, date: date(2026, 3, 2), earnedCoins: 20)
                // The streak doubles the coins of the second day, not its XP: 8 + 10 × 0.75 × 0.98.
                #expect(ExperienceRules.total(challenges: [reading], completions: [second, first]) == 8 + 7)
            }
        }

        @Test func onlyTheRunningAbstinenceRunCountsForXP() async throws {
            try await withTestStore { _ in
                let now = date(2026, 3, 18, 12)
                let quit = ChallengeItem(title: "Rauchfrei", category: .abstinence, recurrence: .daily, startDate: now.addingTimeInterval(-2 * 3_600))
                AbstinenceSettings.recordRelapse(AbstinenceRelapse(id: UUID(), date: now.addingTimeInterval(-3 * 3_600), lasted: 25 * 3_600), for: quit.id)
                AbstinenceSettings.setDifficulty(.easy, for: quit.id)
                // Step XP are half the coins, rounded half up. The old run ended in a relapse and counts
                // nothing; the running one reached 1h and 2h (2 + 3).
                #expect(ExperienceRules.total(challenges: [quit], completions: [], now: now) == 5)
                #expect(ExperienceRules.abstinenceStepXP(.year1) == 420)
            }
        }

        @Test func milestonesPayOnceAndOnlyAfterTheFirstCheck() async throws {
            try await withTestStore { store in
                let depot = MilestoneLadder(kind: .depotValue)
                #expect(depot.thresholds.prefix(6) == [1_000_000, 2_000_000, 3_000_000, 4_000_000, 5_000_000, 7_500_000])
                #expect(depot.thresholds.count == 15)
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

        @Test func anEndlessDepotLadderMovesToTheBadgeSteps() async throws {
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

        @Test func levelCoinsFollowTheLevelAndTableRetroactively() async throws {
            try await withTestStore { store in
                // An older store: levels 6 to 12 paid at the old five per level, one twice.
                for level in 6...12 {
                    store.context.insert(CoinTransaction(title: "Level \(level) erreicht", amount: 5 * level))
                }
                store.context.insert(CoinTransaction(title: "Level 8 erreicht", amount: 40))
                store.context.insert(CoinTransaction(title: "Shop", amount: -30))
                #expect(LevelRewards.level(inTitle: "Rang Gold · Level 25") == 25)
                #expect(LevelRewards.level(inTitle: "Reached level 7") == 7)
                // The level dropped to 10: 11 and 12 go, 6 to 10 pay today's amounts, the floor is 5.
                #expect(LevelRewards.settle(LevelRules.progress(totalXP: LevelRules.xpToReach(10)), context: store.context).isEmpty)
                let levelCoins = { try store.context.fetch(FetchDescriptor<CoinTransaction>())
                    .filter { LevelRewards.level(inTitle: $0.title) != nil }.reduce(0) { $0 + $1.amount } }
                try #expect(levelCoins() == (6...10).reduce(0) { $0 + LevelRules.coins(for: $1) })
                // Reaching 11 again pays it again.
                #expect(LevelRewards.settle(LevelRules.progress(totalXP: LevelRules.xpToReach(11)), context: store.context) == [11])
                try #expect(levelCoins() == (6...11).reduce(0) { $0 + LevelRules.coins(for: $1) })
                try #expect(store.wallet() == levelCoins() - 30)
            }
        }

        @Test func aStepBookedTwiceInOnePeriodKeepsOneBookingAtTodaysReward() async throws {
            try await withTestStore { store in
                MilestoneStore.ensureBuiltIns(available: [.stepsYear])
                let year = try #require(MilestoneStore.all().first { $0.kind == .stepsYear })
                let step = try #require(year.thresholds.first)
                let reachedAt = date(2026, 12, 9, 17)
                var map = RecordTable.map(StoredMilestoneStep.self)
                map[MilestoneStore.reachedKey(year, step: step, now: reachedAt)] = reachedAt
                RecordTable.replace(StoredMilestoneStep.self, with: map)
                let title = "Meilenstein: \(year.title) · \(MilestoneFormat.value(step, ladder: year))"
                store.context.insert(CoinTransaction(date: date(2026, 12, 9, 0), title: title, amount: 4))
                store.context.insert(CoinTransaction(date: reachedAt, title: title, amount: 99))
                // The same step in another year is its own period and stays.
                store.context.insert(CoinTransaction(date: date(2025, 6, 1, 12), title: title, amount: 7))
                MilestoneLedger.reconcile(ladders: MilestoneStore.all(), context: store.context)
                let left = try store.context.fetch(FetchDescriptor<CoinTransaction>()).filter { $0.title == title }
                #expect(left.count == 2)
                #expect(left.first { $0.date == reachedAt }?.amount == MilestoneRules.reward(year, step: step).coins)
                #expect(left.contains { $0.amount == 7 })
            }
        }

        @Test func sameMomentBookingsListTheHighestLevelFirst() {
            let now = Date(timeIntervalSinceReferenceDate: 1_000)
            let bookings = [7, 12, 9].map { CoinTransaction(date: now, title: "Level \($0) erreicht", amount: $0) }
                + [CoinTransaction(date: now.addingTimeInterval(60), title: "Shop", amount: -5)]
            #expect(CoinLedgerOrder.sorted(bookings).map(\.title) == ["Shop", "Level 12 erreicht", "Level 9 erreicht", "Level 7 erreicht"])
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
                #expect(MilestoneRules.xp(stepIndex: 0, difficulty: .hard) == 125)
                #expect(MilestoneFormat.value(25, ladder: books) == "25 Bücher")
                MilestoneBonus.set(3, for: .hard)
                #expect(MilestoneRules.xp(stepIndex: 0, difficulty: .hard) == 150)
                books.focus = .coins
                #expect(MilestoneRules.reward(books, step: 10).coins > MilestoneRules.reward(books, step: 10).xp)
                #expect(MilestoneBonus.abstinenceCoins(.day30, .medium) == 360)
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
            #expect(MilestoneKind.steps.defaultStepSize == nil)
            #expect(MilestoneKind.steps.defaultThresholds == StepBadges.thresholds(.total))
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
                #expect(ExperienceRules.total(challenges: [reading], completions: [thisWeek], now: now) == 6)
                #expect(ExperienceRules.total(challenges: [reading], completions: [lastWeek], now: now) == 3)
            }
        }

        @Test func aRankLevelAnnouncesTheRank() {
            #expect(ProgressionNotices.level(5).title.contains(ExperienceRank.silver.title))
            #expect(!ProgressionNotices.level(6).title.contains(ExperienceRank.silver.title))
            #expect(ProgressionNotices.level(6).body.contains("\(LevelRules.coins(for: 6))"))
        }

        @Test func aTileShowsTheLastReachedStepAndTheNextFive() {
            #expect(MilestoneWindow.indices(count: 4) { $0 < 2 } == 0..<4)
            #expect(MilestoneWindow.indices(count: 19) { $0 < 3 } == 2..<8)
            #expect(MilestoneWindow.indices(count: 19) { _ in false } == 0..<6)
            #expect(MilestoneWindow.indices(count: 19) { $0 < 17 } == 13..<19)
        }

        @Test func refreshingStepsStartAgainEachMonthAndPayAFifth() async throws {
            try await withTestStore { store in
                LinkTable.set(.levelRewarded, key: "milestones", value: "1")
                let month = MilestoneLadder(kind: .stepsMonth)
                MilestoneStore.save(month)
                #expect(month.isRefreshing)
                let december = date(2026, 12, 20)
                let values = MilestoneValues(depotCents: 0, workouts: 0, checkOffs: 0, streak: 0, monthSteps: 160_000, now: december)
                #expect(MilestoneStore.settle(values: values, context: store.context, now: december).map(\.1) == [30_000, 60_000, 150_000])
                #expect(MilestoneStore.settle(values: values, context: store.context, now: december).isEmpty)
                let january = date(2027, 1, 25)
                #expect(MilestoneStore.reached(month, now: january).isEmpty)
                var next = values
                next.now = january
                #expect(MilestoneStore.settle(values: next, context: store.context, now: january).map(\.1) == [30_000, 60_000, 150_000])
                let full = MilestoneRules.reward(base: MilestoneRules.baseXP(stepIndex: 0), difficulty: .medium, focus: .xp).xp
                let perMonth = [30_000, 60_000, 150_000].reduce(0) { $0 + MilestoneRules.reward(month, step: $1).xp }
                #expect(MilestoneStore.earnedXP() == 2 * perMonth)
                #expect(MilestoneRules.reward(month, step: 30_000).xp < full)
            }
        }

        @Test func anEmergencyFundCountsChosenAccountsAndAChallengeLadderCountsItsChecks() async throws {
            try await withTestStore { _ in
                let giro = UUID(), second = UUID(), pot = UUID(), gym = UUID()
                let values = MilestoneValues(
                    depotCents: 0, workouts: 0, checkOffs: 0, streak: 0,
                    challengeCounts: [gym: 12],
                    accountBalances: [giro: 150_000, second: 50_000, pot: 300_000],
                    checkingAccountIDs: [giro, second]
                )
                var fund = MilestoneLadder(kind: .emergencyFund)
                #expect(values.value(for: fund) == 200_000)
                fund.accountIDs = [giro, pot]
                #expect(values.value(for: fund) == 450_000)
                #expect(MilestoneKind.emergencyFund.defaultThresholds.first == 100_000)
                #expect(MilestoneKind.emergencyFund.isMoney)
                MilestoneStore.syncChallengeLadder(challengeID: gym, title: "GYM", enabled: true)
                let ladder = try #require(MilestoneStore.all().first { $0.kind == .challengeCount })
                #expect(ladder.title == "GYM")
                #expect(values.value(for: ladder) == 12)
                #expect(!MilestoneKind.challengeCount.isBuiltIn)
                MilestoneStore.syncChallengeLadder(challengeID: gym, title: "GYM", enabled: false)
                #expect(!MilestoneStore.hasChallengeLadder(gym))
            }
        }

        @Test func theLevelListSortsEarnedXPIntoTheLevelItWasEarnedIn() {
            let day = Date(timeIntervalSince1970: 1_800_000_000)
            let events = [
                ExperienceEvent(date: day, title: "Lesen", source: .challenge, xp: 15),
                ExperienceEvent(date: day.addingTimeInterval(60), title: "Lesen", source: .challenge, xp: 10),
                ExperienceEvent(date: day.addingTimeInterval(120), title: "Depot · 1.000 €", source: .milestone, xp: 40),
            ]
            let levels = ExperienceTimeline.levels(events: events, through: 10)
            #expect(levels.count == 10)
            #expect(levels.map(\.threshold) == (1...10).map(LevelRules.xpToReach))
            // 15 XP stay in level 1; the second check-off (25 in all) reaches level 2, so the
            // milestone counts in level 2 and lifts the total to 65.
            #expect(levels[0].items == [LevelHistoryItem(title: "Lesen", source: .challenge, count: 2, xp: 25)])
            #expect(levels[1].reachedAt == day.addingTimeInterval(60))
            #expect(levels[1].items.map(\.title) == ["Depot · 1.000 €"])
            let current = LevelRules.progress(totalXP: 65).level
            #expect(levels.filter(\.isReached).count == current)
            #expect(levels[current].reachedAt == nil && levels[current].items.isEmpty)
        }

        @Test func theTotalIsTheSumOfTheTimeline() async throws {
            try await withTestStore { _ in
                let now = Date()
                let quit = ChallengeItem(title: "Rauchfrei", category: .abstinence, recurrence: .daily, startDate: now.addingTimeInterval(-26 * 3_600))
                let read = ChallengeItem(title: "Lesen", recurrence: .daily, rewardCoins: 10)
                let checks = (1...3).map { ChallengeCompletion(challengeID: read.id, date: now.addingTimeInterval(Double(-$0) * 86_400), earnedCoins: 10) }
                let events = ExperienceTimeline.events(challenges: [quit, read], completions: checks, now: now)
                #expect(events.map(\.date) == events.map(\.date).sorted())
                #expect(events.contains { $0.source == .abstinence })
                #expect(ExperienceRules.total(challenges: [quit, read], completions: checks, now: now) == events.reduce(0) { $0 + $1.xp })
            }
        }
    }
}
