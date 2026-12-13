import Foundation
import LififyChallenges
import LififyCore
import LififyHealth
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Covers the paths that change or delete real calendar data, through a recording gateway.
    @Suite("Calendar paths")
    @MainActor
    struct CalendarPathTests {
        /// A given hour of the current day, so cleanup does not treat it as a past day.
        private func today(_ hour: Int, _ minute: Int = 0) -> Date {
            Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: .now)!
        }

        /// A finished session from 10:00 to 11:03 today.
        private func finishedSession(planID: UUID = UUID()) -> WorkoutSession {
            var session = WorkoutSession(plan: WorkoutPlan(id: planID, name: "Push"), now: today(10))
            session.finishedAt = today(11, 3)
            return session
        }

        /// Exports everything in the store as a full backup.
        private func fullBackup(_ store: TestStore) throws -> Data {
            try BackupService.exportData(
                accounts: store.all(), entries: store.all(), splits: store.all(), fixedCosts: store.all(),
                variableBudgets: store.all(), pools: store.all(), forecasts: store.all(), shopping: store.all(),
                debts: store.all(), groups: store.all(), lines: store.all(), holdings: store.all(),
                calendarEvents: store.all(), challenges: store.all(), completions: store.all(),
                challengeGroups: store.all(), coinTransactions: store.all(), rewards: store.all(),
                purchases: store.all(), bucketItems: store.all(), scope: .all
            )
        }

        @Test func finishedEventIsDeletedAndCreatedAgain() async throws {
            try await withTestStore { store in
                store.calendar.grantsAccess = true
                let start = date(2026, 3, 2, 10)
                let challenge = ChallengeItem(title: "Lesen", startDate: start)
                let event = ChallengeCalendarEvent(
                    title: "Termin", startDate: start, endDate: date(2026, 3, 2, 11), externalIdentifier: "ios-1"
                )
                store.context.insert(challenge)
                store.context.insert(event)
                ChallengeTimeStore.setMembers([challenge.id], for: event.id)
                ChallengeTimeStore.setActualMinutes(20, for: challenge.id)
                let checkedOff = date(2026, 3, 2, 15)
                let completion = ChallengeCompletion(challengeID: challenge.id, date: checkedOff, earnedCoins: 0)

                await ChallengeTimeService.resize(context: store.context, completions: [completion])?.value

                #expect(store.calendar.deletions == [.init(identifier: "ios-1", occurrenceStart: start)])
                let saved = try #require(store.calendar.savedEvents.first)
                #expect(saved.externalIdentifier == nil)
                #expect(saved.start == checkedOff.addingTimeInterval(-20 * 60))
                #expect(saved.end == checkedOff)
                #expect(event.externalIdentifier == "system-1")
            }
        }

        @Test func resizeWithoutAccessStillMovesTheLocalEvent() async throws {
            try await withTestStore { store in
                let start = date(2026, 3, 2, 10)
                let challenge = ChallengeItem(title: "Lesen", startDate: start)
                let event = ChallengeCalendarEvent(
                    title: "Termin", startDate: start, endDate: date(2026, 3, 2, 11), externalIdentifier: "ios-1"
                )
                store.context.insert(challenge)
                store.context.insert(event)
                ChallengeTimeStore.setMembers([challenge.id], for: event.id)
                ChallengeTimeStore.setActualMinutes(20, for: challenge.id)
                let checkedOff = date(2026, 3, 2, 15)
                let completion = ChallengeCompletion(challengeID: challenge.id, date: checkedOff, earnedCoins: 0)

                await ChallengeTimeService.resize(context: store.context, completions: [completion])?.value

                #expect(event.endDate == checkedOff)
                #expect(event.externalIdentifier == nil)
                #expect(store.calendar.savedEvents.isEmpty)
            }
        }

        @Test func workoutMovesOnlyThatOccurrenceAndChecksOff() async throws {
            try await withTestStore { store in
                store.calendar.grantsAccess = true
                let session = finishedSession()
                let challenge = ChallengeItem(
                    title: "Sport", category: .sport, recurrence: .daily, startDate: days(-3, after: today(9))
                )
                let event = ChallengeCalendarEvent(
                    title: "Sport", startDate: today(9), endDate: today(10),
                    linkedChallengeID: challenge.id, externalIdentifier: "ios-1"
                )
                store.context.insert(challenge)
                store.context.insert(event)
                WorkoutLinkStore.link(planID: session.planID, challengeID: challenge.id)

                await WorkoutCalendarSync.apply(session: session, context: store.context, sessions: [session])

                let saved = try #require(store.calendar.savedEvents.first)
                #expect(saved.externalIdentifier == "ios-1")
                #expect(saved.originalStart == today(9))
                #expect(saved.occurrenceOnly)
                #expect(saved.start == today(10))
                #expect(saved.end == today(11, 5))
                #expect(event.startDate == today(10))
                try #expect(store.all(ChallengeCompletion.self).map(\.challengeID) == [challenge.id])
            }
        }

        @Test func aTrainingOnAnUnplannedDayStillChecksItsChallenge() async throws {
            try await withTestStore { store in
                store.calendar.grantsAccess = true
                let session = finishedSession()
                let todayWeekday = Calendar.current.component(.weekday, from: .now)
                let challenge = ChallengeItem(
                    title: "Gym", category: .sport, recurrence: .weekly, startDate: days(-14, after: today(9))
                )
                challenge.weekdaySet = [todayWeekday % 7 + 1]
                store.context.insert(challenge)
                #expect(!ChallengeService.isDue(challenge, on: session.finishedAt))
                WorkoutLinkStore.link(planID: session.planID, challengeID: challenge.id)

                await WorkoutCalendarSync.apply(session: session, context: store.context, sessions: [session])

                try #expect(store.all(ChallengeCompletion.self).map(\.challengeID) == [challenge.id])
            }
        }

        @Test func workoutKeepsTheLocalTimeWhenCalendarRefuses() async throws {
            try await withTestStore { store in
                let session = finishedSession()
                let challenge = ChallengeItem(
                    title: "Sport", category: .sport, recurrence: .daily, startDate: days(-3, after: today(9))
                )
                let event = ChallengeCalendarEvent(
                    title: "Sport", startDate: today(9), endDate: today(10),
                    linkedChallengeID: challenge.id, externalIdentifier: "ios-1"
                )
                store.context.insert(challenge)
                store.context.insert(event)
                WorkoutLinkStore.link(planID: session.planID, challengeID: challenge.id)

                await WorkoutCalendarSync.apply(session: session, context: store.context, sessions: [session])

                #expect(event.startDate == today(9))
                #expect(event.externalIdentifier == "ios-1")
            }
        }

        @Test func workoutWithoutEventCreatesAManagedOccurrence() async throws {
            try await withTestStore { store in
                store.calendar.grantsAccess = true
                let session = finishedSession()
                let challenge = ChallengeItem(
                    title: "Sport", category: .sport, recurrence: .daily, startDate: days(-3, after: today(9))
                )
                store.context.insert(challenge)
                WorkoutLinkStore.link(planID: session.planID, challengeID: challenge.id)

                await WorkoutCalendarSync.apply(session: session, context: store.context, sessions: [session])

                let created = try #require(try store.all(ChallengeCalendarEvent.self).first)
                #expect(created.linkedChallengeID == challenge.id)
                #expect(created.externalIdentifier == "system-1")
                #expect(created.details.contains(WorkoutCalendarSync.noteMarker))
                #expect(WorkoutLinkStore.isManaged(eventID: created.id))
            }
        }

        @Test func aTrainingWithoutAnySlotGetsItsOwnEventInTheTrainingCalendar() async throws {
            try await withTestStore { store in
                store.calendar.grantsAccess = true
                let session = finishedSession()
                let earlier = ChallengeCalendarEvent(
                    title: "Push", startDate: days(-7, after: today(9)), endDate: days(-7, after: today(10)), externalIdentifier: "ios-train"
                )
                store.context.insert(earlier)
                WorkoutLinkStore.link(planID: session.planID, eventID: earlier.id, managed: false)

                await WorkoutCalendarSync.apply(session: session, context: store.context, sessions: [session])

                let created = try #require(try store.all(ChallengeCalendarEvent.self).first { $0.id != earlier.id })
                #expect(created.title == session.planName)
                #expect(created.startDate == today(10))
                #expect(created.linkedChallengeID == nil)
                #expect(WorkoutLinkStore.eventIDs(for: session.planID).contains(created.id))
                let saved = try #require(store.calendar.savedEvents.last)
                #expect(saved.calendarOfEvent == "ios-train")
            }
        }

        @Test func aTrainingOffItsDayCopiesTheLinkedSeriesAndChecksItsChallenge() async throws {
            try await withTestStore { store in
                store.calendar.grantsAccess = true
                let session = finishedSession()
                let challenge = ChallengeItem(title: "Sport", category: .sport, recurrence: .weekly, startDate: days(-14, after: today(9)))
                let series = ChallengeCalendarEvent(
                    title: "Gym", startDate: days(-2, after: today(18)), endDate: days(-2, after: today(19)),
                    colorHex: "#AA3355", icon: "dumbbell", linkedChallengeID: challenge.id, externalIdentifier: "ios-series"
                )
                store.context.insert(challenge)
                store.context.insert(series)
                WorkoutLinkStore.link(planID: session.planID, challengeID: challenge.id)

                await WorkoutCalendarSync.backfillMissingEvents(sessions: [session], context: store.context)

                let copy = try #require(try store.all(ChallengeCalendarEvent.self).first { $0.id != series.id && $0.startDate == today(10) })
                #expect(copy.title == "Gym: Push")
                #expect(copy.colorHex == "#AA3355")
                #expect(copy.linkedChallengeID == challenge.id)
                #expect(store.calendar.savedEvents.last?.calendarOfEvent == "ios-series")
                try #expect(store.all(ChallengeCompletion.self).map(\.challengeID) == [challenge.id])
                // A second run finds the event and adds nothing.
                await WorkoutCalendarSync.backfillMissingEvents(sessions: [session], context: store.context)
                try #expect(store.all(ChallengeCalendarEvent.self).count == 2)
            }
        }

        @Test func aComingSeriesCountsAndAPlainCopyIsReplacedOnce() async throws {
            try await withTestStore { store in
                store.calendar.grantsAccess = true
                let session = finishedSession()
                let challenge = ChallengeItem(title: "Sport", category: .sport, recurrence: .weekly, startDate: days(-14, after: today(9)))
                let coming = ChallengeCalendarEvent(
                    title: "GYM", startDate: days(1, after: today(19)), endDate: days(1, after: today(21)),
                    linkedChallengeID: challenge.id, externalIdentifier: "ios-gym"
                )
                let plain = ChallengeCalendarEvent(
                    title: "Push", details: "\(WorkoutCalendarSync.noteMarker)\nPush", startDate: today(10), endDate: today(11, 5),
                    externalIdentifier: "ios-plain"
                )
                [coming, plain].forEach(store.context.insert)
                store.context.insert(challenge)
                WorkoutLinkStore.link(planID: session.planID, challengeID: challenge.id)
                WorkoutLinkStore.link(planID: session.planID, eventID: plain.id, managed: true)
                #expect(WorkoutCalendarSync.standaloneTitle(series: "GYM", plan: "Unterkörper") == "GYM: Unterkörper")
                #expect(WorkoutCalendarSync.standaloneTitle(series: "push", plan: "Push") == "Push")

                #expect(await WorkoutCalendarSync.replacePlainCopies(sessions: [session], context: store.context) == 1)
                let events = try store.all(ChallengeCalendarEvent.self)
                #expect(!events.contains { $0.id == plain.id })
                let copy = try #require(events.first { $0.title == "GYM: Push" })
                #expect(copy.linkedChallengeID == challenge.id)
                #expect(store.calendar.savedEvents.last?.calendarOfEvent == "ios-gym")
                #expect(await WorkoutCalendarSync.replacePlainCopies(sessions: [session], context: store.context) == 0)
            }
        }

        @Test func aWorkoutAddedAfterwardsMovesItsEventAndChecksThatDay() async throws {
            try await withTestStore { store in
                store.calendar.grantsAccess = true
                let plan = WorkoutPlan(name: "Push", exercises: [
                    WorkoutPlanExercise(code: "0025", name: "Bank", sets: [WorkoutPlanSet(weightKg: 60, reps: 8), WorkoutPlanSet(weightKg: 60, reps: 0)])
                ])
                let yesterday = days(-1, after: today(17))
                let session = WorkoutBackfill.session(plan: plan, start: yesterday, minutes: 60)
                #expect(session.finishedAt == days(-1, after: today(18)))
                #expect(session.exercises[0].sets.map(\.completed) == [true, false])
                #expect(WorkoutBackfill.usualMinutes(of: plan, sessions: []) == 60)
                #expect(WorkoutBackfill.usualMinutes(of: plan, sessions: [session]) == 60)

                let challenge = ChallengeItem(title: "Sport", category: .sport, recurrence: .daily, startDate: days(-7, after: today(9)))
                let event = ChallengeCalendarEvent(
                    title: "GYM", startDate: days(-1, after: today(19)), endDate: days(-1, after: today(21)),
                    linkedChallengeID: challenge.id, externalIdentifier: "ios-gym"
                )
                store.context.insert(challenge)
                store.context.insert(event)
                WorkoutLinkStore.link(planID: plan.id, challengeID: challenge.id)

                await WorkoutCalendarSync.apply(session: session, context: store.context, sessions: [session])

                #expect(event.startDate == days(-1, after: today(17)))
                let completion = try #require(try store.all(ChallengeCompletion.self).first)
                #expect(completion.challengeID == challenge.id)
                #expect(Calendar.current.isDate(completion.date, inSameDayAs: yesterday))
            }
        }

        @Test func cleanupDeletesAMissedPastOccurrence() async throws {
            try await withTestStore { store in
                store.calendar.grantsAccess = true
                let past = days(-2, after: today(9))
                let planID = UUID()
                let challenge = ChallengeItem(title: "Sport", category: .sport, recurrence: .daily, startDate: past)
                let event = ChallengeCalendarEvent(
                    title: "Sport", startDate: past, endDate: past.addingTimeInterval(3_600),
                    linkedChallengeID: challenge.id, externalIdentifier: "ios-1"
                )
                store.context.insert(challenge)
                store.context.insert(event)
                WorkoutLinkStore.link(planID: planID, challengeID: challenge.id)

                await WorkoutCalendarSync.cleanup(context: store.context, sessions: [])

                #expect(store.calendar.deletions == [.init(identifier: "ios-1", occurrenceStart: past)])
                try #expect(store.all(ChallengeCalendarEvent.self).isEmpty)
            }
        }

        @Test func cleanupKeepsCoveredTodayAndUnrelatedEvents() async throws {
            try await withTestStore { store in
                store.calendar.grantsAccess = true
                let past = days(-2, after: today(9))
                let planID = UUID()
                var session = WorkoutSession(plan: WorkoutPlan(id: planID, name: "Push"), now: past)
                session.finishedAt = past.addingTimeInterval(1_800)
                let challenge = ChallengeItem(title: "Sport", category: .sport, recurrence: .daily, startDate: past)
                let covered = ChallengeCalendarEvent(
                    title: "Sport", startDate: past, endDate: past.addingTimeInterval(3_600),
                    linkedChallengeID: challenge.id, externalIdentifier: "ios-1"
                )
                let current = ChallengeCalendarEvent(
                    title: "Sport", startDate: today(9), endDate: today(10),
                    linkedChallengeID: challenge.id, externalIdentifier: "ios-2"
                )
                let unrelated = ChallengeCalendarEvent(
                    title: "Arzt", startDate: past, endDate: past.addingTimeInterval(3_600), externalIdentifier: "ios-3"
                )
                [covered, current, unrelated].forEach(store.context.insert)
                store.context.insert(challenge)
                WorkoutLinkStore.link(planID: planID, challengeID: challenge.id)

                await WorkoutCalendarSync.cleanup(context: store.context, sessions: [session])

                #expect(store.calendar.deletions.isEmpty)
                try #expect(store.all(ChallengeCalendarEvent.self).count == 3)
            }
        }

        @Test func abstinenceBonusPaysOnceAndAgainAfterARelapse() async throws {
            try await withTestStore { store in
                let start = date(2026, 3, 9, 11)
                let now = date(2026, 3, 10, 12)
                let challenge = ChallengeItem(title: "Rauchfrei", category: .abstinence, startDate: start, rewardCoins: 10)
                store.context.insert(challenge)

                AbstinenceService.settle(context: store.context, now: now)
                let paid = try store.wallet()
                #expect(paid > 0)
                #expect(AbstinenceSettings.awarded(for: challenge.id).contains(AbstinenceMilestone.hour24.rawValue))
                AbstinenceService.settle(context: store.context, now: now)
                try #expect(store.wallet() == paid)

                AbstinenceService.relapse(challenge, context: store.context, now: now)
                #expect(challenge.startDate == now)
                #expect(AbstinenceSettings.relapses(for: challenge.id).count == 1)
                #expect(AbstinenceSettings.awarded(for: challenge.id).isEmpty)
                // The relapse takes back everything the run paid.
                try #expect(store.wallet() == 0)

                AbstinenceService.settle(context: store.context, now: now.addingTimeInterval(2 * 3_600))
                #expect(AbstinenceSettings.awarded(for: challenge.id).contains(AbstinenceMilestone.hour1.rawValue))
            }
        }

        @Test func aRelapseTakesBackTheRunsCoinsAndXPButNeverBelowZero() async throws {
            try await withTestStore { store in
                let start = date(2026, 3, 1, 11)
                let now = date(2026, 3, 9, 12)
                let challenge = ChallengeItem(title: "Rauchfrei", category: .abstinence, startDate: start, rewardCoins: 9)
                store.context.insert(challenge)
                store.context.insert(CoinTransaction(date: start, title: "Anderes", amount: 50))
                AbstinenceService.settle(context: store.context, now: now)
                let days = try store.all(ChallengeCompletion.self)
                #expect(days.allSatisfy { $0.earnedCoins == 3 })
                let before = ExperienceRules.total(challenges: [challenge], completions: days, now: now)
                #expect(before > 0)

                AbstinenceService.relapse(challenge, context: store.context, now: now)
                try #expect(store.wallet() == 50)
                let after = ExperienceRules.total(challenges: [challenge], completions: try store.all(ChallengeCompletion.self), now: now)
                #expect(after <= ExperienceRules.abstinenceDayXP)

                // Coins spent in the shop are not taken twice: the wallet stops at zero.
                AbstinenceService.settle(context: store.context, now: date(2026, 3, 12, 12))
                let spent = try store.wallet() - 10
                store.context.insert(CoinTransaction(date: date(2026, 3, 12, 13), title: "Shop", amount: -spent))
                AbstinenceService.relapse(challenge, context: store.context, now: date(2026, 3, 12, 14))
                try #expect(store.wallet() == 0)
            }
        }

        @Test func aNewDifficultyBooksTheCoinDifferenceOfReachedSteps() async throws {
            try await withTestStore { store in
                let start = date(2026, 3, 1, 11)
                let challenge = ChallengeItem(title: "Rauchfrei", category: .abstinence, startDate: start, rewardCoins: 9)
                store.context.insert(challenge)
                AbstinenceSettings.setDifficulty(.easy, for: challenge.id)
                AbstinenceService.settle(context: store.context, now: date(2026, 3, 2, 12))
                let reached = AbstinenceSettings.awarded(for: challenge.id).compactMap(AbstinenceMilestone.init(rawValue:))
                #expect(!reached.isEmpty)
                let before = try store.wallet()
                let expected = reached.reduce(0) { $0 + MilestoneBonus.abstinenceCoins($1, .hard) - MilestoneBonus.abstinenceCoins($1, .easy) }
                #expect(AbstinenceService.changeDifficulty(challenge, to: .hard, context: store.context) == expected)
                try #expect(store.wallet() == before + expected)
                // Back to easy takes the same amount out again; the same difficulty books nothing.
                AbstinenceService.changeDifficulty(challenge, to: .easy, context: store.context)
                try #expect(store.wallet() == before)
                #expect(AbstinenceService.changeDifficulty(challenge, to: .easy, context: store.context) == 0)
            }
        }

        @Test func stepBonusesFollowTheCurrentTableRetroactively() async throws {
            try await withTestStore { store in
                let start = date(2026, 3, 1, 11)
                let challenge = ChallengeItem(title: "Rauchfrei", category: .abstinence, startDate: start, rewardCoins: 9)
                store.context.insert(challenge)
                AbstinenceSettings.setDifficulty(.medium, for: challenge.id)
                AbstinenceService.settle(context: store.context, now: date(2026, 3, 2, 12))
                let reached = AbstinenceSettings.awarded(for: challenge.id).compactMap(AbstinenceMilestone.init(rawValue:))
                let target = reached.reduce(0) { $0 + MilestoneBonus.abstinenceCoins($1, .medium) }
                // A bonus booked under an older, higher table and an old correction are brought in line.
                let bonuses = try store.context.fetch(FetchDescriptor<CoinTransaction>()).filter { $0.title.hasPrefix("Bonus: ") }
                bonuses.first?.amount += 100
                store.context.insert(CoinTransaction(date: date(2026, 3, 2, 9), title: "Schwierigkeit angepasst: Rauchfrei", amount: 40, referenceID: challenge.id))
                let before = try store.wallet()
                #expect(AbstinenceService.reconcileStepCoins(challenge, context: store.context, now: date(2026, 3, 2, 12)) == -140)
                try #expect(store.wallet() == before - 140)
                let paid = try store.context.fetch(FetchDescriptor<CoinTransaction>())
                    .filter { $0.referenceID == challenge.id && $0.title.hasPrefix("Bonus: ") }
                    .reduce(0) { $0 + $1.amount }
                #expect(paid == target)
                #expect(AbstinenceService.reconcileStepCoins(challenge, context: store.context, now: date(2026, 3, 2, 12)) == 0)
            }
        }

        @Test func abstinenceDaysPayAThirdAndStepsThreeTimesAsMuch() {
            #expect(AbstinenceRewards.dailyCoins(9) == 3)
            #expect(AbstinenceRewards.dailyCoins(1) == 1)
            #expect(AbstinenceRewards.dailyCoins(0) == 0)
            #expect(MilestoneBonus.abstinenceBaseCoins(.hour1) == 4)
            #expect(MilestoneBonus.standard(.hard) == 2.5)
            #expect(AbstinenceRewards.forfeit(paid: 120, balance: 80) == 80)
            #expect(AbstinenceRewards.forfeit(paid: 120, balance: -10) == 0)
            #expect(AbstinenceRewards.forfeit(paid: 30, balance: 80) == 30)
        }

        @Test func fullRestoreKeepsEventLinksAndLeavesTheCalendarAlone() async throws {
            try await withTestStore { store in
                store.calendar.grantsAccess = true
                let start = date(2026, 3, 2, 10)
                let challenge = ChallengeItem(title: "Lesen", startDate: start)
                let event = ChallengeCalendarEvent(
                    title: "Termin", startDate: start, endDate: date(2026, 3, 2, 11),
                    linkedChallengeID: challenge.id, externalIdentifier: "ios-1"
                )
                store.context.insert(challenge)
                store.context.insert(event)
                try store.context.save()
                let data = try fullBackup(store)

                try BackupService.resetApp(from: store.context)
                try store.context.save()
                try BackupService.restore(data: data, into: store.context)
                try store.context.save()

                let restored = try #require(try store.all(ChallengeCalendarEvent.self).first)
                #expect(restored.id == event.id)
                #expect(restored.linkedChallengeID == challenge.id)
                #expect(restored.externalIdentifier == "ios-1")
                #expect(restored.startDate == start)
                #expect(store.calendar.savedEvents.isEmpty)
                #expect(store.calendar.deletions.isEmpty)
            }
        }

        @Test func healthRestoreLeavesTheCalendarAlone() async throws {
            try await withTestStore { store in
                store.calendar.grantsAccess = true
                let workouts = WorkoutStore(fileURL: WorkoutStore.defaultFileURL())
                let plan = WorkoutPlan(name: "Push")
                workouts.save(plan: plan)
                let data = try BackupService.exportData(
                    accounts: [], entries: [], splits: [], fixedCosts: [], variableBudgets: [], pools: [],
                    forecasts: [], shopping: [], debts: [], groups: [], lines: [], holdings: [],
                    calendarEvents: [], challenges: [], completions: [], challengeGroups: [],
                    coinTransactions: [], rewards: [], purchases: [], bucketItems: [],
                    scope: .training,
                    workoutSnapshot: workouts.exportSnapshotData()
                )

                WorkoutStore.clearStored()
                try BackupService.restore(data: data, into: store.context)

                #expect(WorkoutStore(fileURL: WorkoutStore.defaultFileURL()).plans.map(\.id) == [plan.id])
                #expect(store.calendar.savedEvents.isEmpty)
                #expect(store.calendar.deletions.isEmpty)
            }
        }

        @Test func syncImportsEventsAndRemovesVanishedOnes() async throws {
            try await withTestStore { store in
                store.calendar.grantsAccess = true
                let vanished = ChallengeCalendarEvent(
                    title: "Weg", startDate: today(8), endDate: today(9), externalIdentifier: "ios-gone", isReadOnly: true
                )
                store.context.insert(vanished)
                try store.context.save()
                store.calendar.storedEvents = [CalendarEventSnapshot(
                    identifier: "ios-new", title: "Neu", notes: "Notiz",
                    startDate: today(12), endDate: today(13), isAllDay: false
                )]

                await EventKitSyncService().sync(
                    context: store.context,
                    existingEvents: [vanished],
                    existingChallenges: [],
                    promptForAccess: false
                )

                let events = try store.all(ChallengeCalendarEvent.self)
                #expect(events.map(\.externalIdentifier) == ["ios-new"])
                #expect(events.first?.details == "Notiz")
            }
        }
    }
}
