import Foundation
import LififyChallenges
import LififyCore
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The planner that spreads notices: one by one, two per hour at most, mostly 14:00 to 22:00, quiet at night.
    @Suite("Notice schedule")
    struct NoticeScheduleTests {
        private var calendar: Calendar {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
            return calendar
        }

        private func time(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)) ?? .distantPast
        }

        private var now: Date { time(10, 9) }

        private func hour(_ date: Date) -> Int { calendar.component(.hour, from: date) }

        private func plan(_ items: [NoticeSchedule.Item], occupied: [Date] = []) -> NoticeSchedule.Plan {
            NoticeSchedule.plan(items, occupied: occupied, now: now, calendar: calendar)
        }

        private func evenings(_ count: Int, kind: NoticeKind = .openChallenge) -> [NoticeSchedule.Item] {
            (0..<count).map { NoticeSchedule.Item(id: "n\($0)", kind: kind, wanted: time(10, 20)) }
        }

        @Test func noticesWantedAtTheSameMinuteArriveOneByOne() {
            let result = plan(evenings(5))
            let sorted = result.times.values.sorted()
            #expect(sorted.count == 5)
            for pair in zip(sorted, sorted.dropFirst()) {
                #expect(pair.1.timeIntervalSince(pair.0) >= 30 * 60)
            }
        }

        @Test func atMostTwoNoticesFallInAnyHour() {
            let result = plan(evenings(8) + [NoticeSchedule.Item(id: "briefing", kind: .userTimed, wanted: time(10, 19, 40))])
            let sorted = result.times.values.sorted()
            for index in 0..<max(0, sorted.count - 2) {
                #expect(sorted[index + 2].timeIntervalSince(sorted[index]) >= 3600)
            }
        }

        @Test func flexibleNoticesStayBetweenTwoAndTenPm() {
            let early = NoticeSchedule.Item(id: "early", kind: .openChallenge, wanted: time(10, 9))
            let late = NoticeSchedule.Item(id: "late", kind: .openChallenge, wanted: time(10, 23))
            let result = plan([early, late] + evenings(3))
            #expect(result.times.values.allSatisfy { (14..<22).contains(hour($0)) })
        }

        @Test func nothingArrivesBetweenMidnightAndSix() {
            let night = NoticeSchedule.Item(id: "night", kind: .userTimed, wanted: time(11, 3))
            let early = NoticeSchedule.Item(id: "early", kind: .reminder, wanted: time(11, 4))
            let result = plan([night, early])
            #expect(result.times.values.allSatisfy { !(0..<6).contains(hour($0)) })
            #expect(result.times["night"] == time(11, 6))
        }

        @Test func aTimeThePersonChoseIsKeptUnlessItCollides() {
            let briefing = NoticeSchedule.Item(id: "briefing", kind: .userTimed, wanted: time(11, 8))
            let second = NoticeSchedule.Item(id: "second", kind: .userTimed, wanted: time(11, 8))
            let result = plan([briefing, second])
            #expect(result.times["briefing"] == time(11, 8))
            #expect(result.times["second"] == time(11, 8, 30))
        }

        @Test func aSportReminderKeepsItsMinuteAndOthersMakeRoom() {
            let sport = NoticeSchedule.Item(id: "sport", kind: .beforeEvent, wanted: time(10, 17, 45))
            let other = NoticeSchedule.Item(id: "other", kind: .openChallenge, wanted: time(10, 17, 50))
            let result = plan([other, sport])
            #expect(result.times["sport"] == time(10, 17, 45))
            let gap = abs((result.times["other"] ?? .distantPast).timeIntervalSince(time(10, 17, 45)))
            #expect(gap >= 30 * 60)
        }

        @Test func untouchedKindsAreNeverPlanned() {
            let timer = NoticeSchedule.Item(id: "rest", kind: .restTimer, wanted: time(10, 3))
            let reaction = NoticeSchedule.Item(id: "now", kind: .reaction, wanted: time(10, 3))
            let result = plan([timer, reaction])
            #expect(result.times.isEmpty && result.dropped.isEmpty)
        }

        @Test func occupiedTimesPushNoticesAway() {
            let result = plan(evenings(1), occupied: [time(10, 20)])
            let gap = abs((result.times["n0"] ?? .distantPast).timeIntervalSince(time(10, 20)))
            #expect(gap >= 30 * 60)
        }

        @Test func aFullDayDropsTheLeastImportantAndKeepsTheStreakWarning() {
            let notes = (0..<20).map { NoticeSchedule.Item(id: "note\($0)", kind: .daySummary, wanted: time(10, 20)) }
            let warning = NoticeSchedule.Item(id: "streak", kind: .streakWarning, wanted: time(10, 18))
            let result = plan(notes + [warning])
            #expect(result.times["streak"] != nil)
            #expect(result.times.count == 16)
            #expect(result.dropped.count == 5)
        }

        @Test func aFullDayRollsMilestonesToTheNextDay() {
            let filler = (0..<16).map { NoticeSchedule.Item(id: "f\($0)", kind: .streakWarning, wanted: time(10, 14)) }
            let bonus = NoticeSchedule.Item(id: "bonus", kind: .milestone, wanted: time(10, 20))
            let result = plan(filler + [bonus])
            let placed = result.times["bonus"] ?? .distantPast
            #expect(calendar.component(.day, from: placed) == 11)
            #expect((14..<22).contains(hour(placed)))
        }

        @Test func aReplanKeepsTheSameTimes() {
            let items = evenings(4)
            let first = plan(items)
            let again = plan(items.map { NoticeSchedule.Item(id: $0.id, kind: $0.kind, wanted: $0.wanted) })
            #expect(first == again)
        }

        @Test func burstsOfImmediateNoticesAreSpaced() {
            let first = NoticeSchedule.stagger(now: now, nextFree: .distantPast)
            let second = NoticeSchedule.stagger(now: now, nextFree: first.nextFree)
            let third = NoticeSchedule.stagger(now: now, nextFree: second.nextFree)
            #expect(first.delay == 0)
            #expect(second.delay == NoticeSchedule.immediateSpacing)
            #expect(third.delay == 2 * NoticeSchedule.immediateSpacing)
        }

        private func sportRequests(eventAt hourOfEvent: Int, day: Int = 10) -> [ChallengeNudgeRequest] {
            let id = UUID()
            let clock = NudgeClock(hour: hourOfEvent, minute: 0)
            let item = ChallengeNudgeItem(id: id, title: "Laufen", clocks: [clock], isSport: true)
            return ChallengeNudgePlan.requests(days: [ChallengeNudgeDay(day: time(day, 0), items: [item])], now: now, calendar: calendar)
        }

        @Test func aSportChallengeWithAnEventAtSixPmRemindsAtQuarterToSix() throws {
            let reminder = try #require(sportRequests(eventAt: 18).first { $0.id.contains("clock") })
            #expect(reminder.fire == time(10, 17, 45))
            #expect(reminder.kind == .beforeEvent)
            let result = plan([NoticeSchedule.Item(id: reminder.id, kind: reminder.kind, wanted: reminder.fire)])
            #expect(result.times[reminder.id] == time(10, 17, 45))
        }

        @Test func aSportReminderInTheQuietHoursComesTheEveningBefore() throws {
            let reminder = try #require(sportRequests(eventAt: 5, day: 11).first { $0.id.contains("clock") })
            #expect(reminder.fire == time(10, 20))
            #expect(!(0..<6).contains(hour(reminder.fire)))
        }

        @Test func otherChallengesRemindAtTheStartOfTheEvent() throws {
            let item = ChallengeNudgeItem(id: UUID(), title: "Lesen", clocks: [NudgeClock(hour: 18, minute: 0)])
            let requests = ChallengeNudgePlan.requests(days: [ChallengeNudgeDay(day: time(10, 0), items: [item])], now: now, calendar: calendar)
            let reminder = try #require(requests.first { $0.id.contains("clock") })
            #expect(reminder.fire == time(10, 18))
            #expect(reminder.kind == .userTimed)
        }

        @Test func theBriefingIsNeverMovedEvenOnACollision() {
            let briefing = NoticeSchedule.Item(id: "briefing", kind: .briefing, wanted: time(11, 8))
            let event = NoticeSchedule.Item(id: "event", kind: .userTimed, wanted: time(11, 8))
            let sport = NoticeSchedule.Item(id: "sport", kind: .beforeEvent, wanted: time(11, 8, 10))
            let result = plan([event, sport, briefing])
            #expect(result.times["briefing"] == time(11, 8))
            #expect(result.times["event"] != time(11, 8))
        }

        @Test func aBriefingInTheQuietHoursStillArrivesAtItsTime() {
            let briefing = NoticeSchedule.Item(id: "briefing", kind: .briefing, wanted: time(11, 5))
            #expect(plan([briefing]).times["briefing"] == time(11, 5))
        }

        @Test func aReactionInTheQuietHoursWaitsForTheirEnd() {
            let rules = NoticeRules.standard
            let result = NoticeSchedule.immediate(now: time(11, 3), nextFree: .distantPast, rules: rules, calendar: calendar)
            #expect(result.fire == time(11, 6))
            let second = NoticeSchedule.immediate(now: time(11, 3), nextFree: result.nextFree, rules: rules, calendar: calendar)
            #expect(second.fire == time(11, 6).addingTimeInterval(NoticeSchedule.immediateSpacing))
        }

        @Test func aReactionOutsideTheQuietHoursIsImmediate() {
            let result = NoticeSchedule.immediate(now: time(11, 15), nextFree: .distantPast, rules: .standard, calendar: calendar)
            #expect(result.fire == time(11, 15))
        }

        @Test func quietHoursMayCrossMidnight() {
            let rules = NoticeRules(quietStart: 22, quietEnd: 7, perHour: 2)
            #expect(rules.isQuiet(hour: 23) && rules.isQuiet(hour: 3) && !rules.isQuiet(hour: 7) && !rules.isQuiet(hour: 21))
            let late = NoticeSchedule.immediate(now: time(10, 23), nextFree: .distantPast, rules: rules, calendar: calendar)
            #expect(late.fire == time(11, 7))
            let night = NoticeSchedule.immediate(now: time(11, 3), nextFree: .distantPast, rules: rules, calendar: calendar)
            #expect(night.fire == time(11, 7))
            let reminder = NoticeSchedule.Item(id: "r", kind: .userTimed, wanted: time(10, 23))
            let planned = NoticeSchedule.plan([reminder], now: now, calendar: calendar, rules: rules)
            #expect(planned.times["r"] == time(11, 7))
        }

        @Test func equalStartAndEndMeansNoQuietHours() {
            let rules = NoticeRules(quietStart: 5, quietEnd: 5, perHour: 2)
            #expect((0..<24).allSatisfy { !rules.isQuiet(hour: $0) })
            #expect(rules.quietEnd(after: now, calendar: calendar) == nil)
        }

        @Test func aCapOfOneSpacesNoticesAnHourApart() {
            let rules = NoticeRules(quietStart: 0, quietEnd: 6, perHour: 1)
            let result = NoticeSchedule.plan(evenings(4), now: now, calendar: calendar, rules: rules)
            let sorted = result.times.values.sorted()
            #expect(sorted.count == 4)
            for pair in zip(sorted, sorted.dropFirst()) { #expect(pair.1.timeIntervalSince(pair.0) >= 3600) }
        }

        @Test func aCapOfFourAllowsFourWithinAnHour() {
            let rules = NoticeRules(quietStart: 0, quietEnd: 6, perHour: 4)
            let result = NoticeSchedule.plan(evenings(8), now: now, calendar: calendar, rules: rules)
            let sorted = result.times.values.sorted()
            #expect(sorted.count == 8)
            #expect(sorted[3].timeIntervalSince(sorted[0]) < 3600)
            for pair in zip(sorted, sorted.dropFirst()) { #expect(pair.1.timeIntervalSince(pair.0) >= 15 * 60) }
            for index in 0..<(sorted.count - 4) { #expect(sorted[index + 4].timeIntervalSince(sorted[index]) >= 3600) }
        }

        @Test func rulesPullValuesIntoRange() {
            let rules = NoticeRules(quietStart: -3, quietEnd: 40, perHour: 9)
            #expect(rules.quietStart == 0 && rules.quietEnd == 23 && rules.perHour == 4)
        }

        @Test func storedRulesDefaultToToday() async throws {
            try await withTestStore { store in
                #expect(NoticeRules.current == .standard)
                store.defaults.set(22, forKey: NoticeRules.quietStartKey)
                store.defaults.set(7, forKey: NoticeRules.quietEndKey)
                store.defaults.set(3, forKey: NoticeRules.perHourKey)
                #expect(NoticeRules.current == NoticeRules(quietStart: 22, quietEnd: 7, perHour: 3))
            }
        }

        @MainActor @Test func theLimitsGoIntoTheBackup() {
            for key in [NoticeRules.quietStartKey, NoticeRules.quietEndKey, NoticeRules.perHourKey] {
                #expect(BackupDefaults.appKeys.contains(key))
            }
        }

        @Test func theRestTimerIsNotAPlannedKind() {
            #expect(NoticeKind.restTimer.placement == .untouched)
            #expect(NoticeKind.reaction.placement == .untouched)
        }
    }
}
