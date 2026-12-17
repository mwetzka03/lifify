import Foundation
import LififyCore
import LififyFinance
import LififyHealth
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The date math of the Home week strip and month grid.
    @Suite("Home calendar")
    struct HomeCalendarTests {
        private var calendar: Calendar { HomeCalendar.mondayCalendar }

        private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
            calendar.date(from: DateComponents(year: year, month: month, day: day))!
        }

        @Test func aWeekRunsFromMondayToSunday() {
            // 2026-12-16 is a Wednesday.
            let week = HomeCalendar.week(around: day(2026, 12, 16))
            #expect(week.count == 7)
            #expect(week.first == day(2026, 12, 14))
            #expect(week.last == day(2026, 12, 20))
            #expect(calendar.component(.weekday, from: week[0]) == 2)
            #expect(HomeCalendar.week(around: day(2026, 12, 20)).first == day(2026, 12, 14))
            #expect(HomeCalendar.week(around: day(2026, 12, 14)).first == day(2026, 12, 14))
        }

        @Test func aWeekCrossesTheYearEnd() {
            let week = HomeCalendar.week(around: day(2026, 12, 31))
            #expect(week.first == day(2026, 12, 28))
            #expect(week.last == day(2027, 1, 3))
        }

        @Test func theMonthGridIsFilledToWholeWeeksStartingOnMonday() {
            // December 2026 starts on a Tuesday and ends on a Thursday.
            let grid = HomeCalendar.monthGrid(around: day(2026, 12, 16))
            #expect(grid.count % 7 == 0)
            #expect(grid.count == 35)
            #expect(grid.first?.date == day(2026, 11, 30))
            #expect(grid.first?.isInMonth == false)
            #expect(grid[1].date == day(2026, 12, 1) && grid[1].isInMonth)
            #expect(grid.last?.date == day(2027, 1, 3))
            #expect(grid.filter(\.isInMonth).count == 31)
        }

        @Test func aMonthThatStartsOnMondayHasNoLeadingDays() {
            // June 2026 starts on a Monday and ends on a Tuesday.
            let grid = HomeCalendar.monthGrid(around: day(2026, 6, 10))
            #expect(grid.first?.date == day(2026, 6, 1) && grid.first?.isInMonth == true)
            #expect(grid.last?.date == day(2026, 7, 5))
            #expect(grid.count == 35)
        }

        @Test func movingGoesByAWeekOrAMonthAndClampsTheDay() {
            #expect(HomeCalendar.move(day(2026, 12, 16), mode: .week, by: 1) == day(2026, 12, 23))
            #expect(HomeCalendar.move(day(2026, 12, 16), mode: .week, by: -1) == day(2026, 12, 9))
            #expect(HomeCalendar.move(day(2026, 12, 31), mode: .month, by: 2) == day(2027, 2, 28))
        }

        @Test func homeOpensInTheWeekUnlessSettingsSayOtherwise() async throws {
            try await withTestStore { store in
                #expect(HomeCalendarMode.default == .week)
                #expect(HomeCalendarMode.allCases == [.day, .week, .month])
                store.defaults.set("month", forKey: HomeCalendarMode.defaultKey)
                #expect(HomeCalendarMode.default == .month)
                store.defaults.set("garbage", forKey: HomeCalendarMode.defaultKey)
                #expect(HomeCalendarMode.default == .week)
            }
        }

        @Test @MainActor func theHomeModeSettingTravelsInTheBackup() {
            #expect(BackupDefaults.appKeys.contains(HomeCalendarMode.defaultKey))
        }

        @Test func bookingsAreThoseOfTheSelectedDayNewestFirst() {
            let morning = day(2026, 12, 15).addingTimeInterval(3600 * 8)
            let evening = day(2026, 12, 15).addingTimeInterval(3600 * 20)
            let list = [
                LedgerEntry(date: morning, title: "A", amountCents: -100, kind: .expense),
                LedgerEntry(date: day(2026, 12, 16), title: "B", amountCents: -100, kind: .expense),
                LedgerEntry(date: evening, title: "C", amountCents: -100, kind: .expense)
            ]
            let titles = HomeBookings.entries(list, on: day(2026, 12, 15), calendar: calendar).map(\.title)
            #expect(titles == ["C", "A"])
        }

        @Test func stepsShowTheDayAndInMonthModeTheMonthTotalAndAverage() {
            let now = day(2026, 12, 16).addingTimeInterval(3600 * 12)
            let values = [
                HealthDayValue(date: day(2026, 12, 1), value: 4000),
                HealthDayValue(date: day(2026, 12, 2), value: 8000),
                HealthDayValue(date: day(2026, 12, 16), value: 3000),
                HealthDayValue(date: day(2026, 11, 30), value: 99_000)
            ]
            let week = HomeSteps.figures(values, selected: day(2026, 12, 2), mode: .week, now: now, calendar: calendar)
            #expect(week == HomeStepFigures(day: 8000, monthTotal: nil, monthAverage: nil))
            let month = HomeSteps.figures(values, selected: day(2026, 12, 2), mode: .month, now: now, calendar: calendar)
            // Today's unfinished 3,000 count in the total but not in the average of finished days.
            #expect(month == HomeStepFigures(day: 8000, monthTotal: 15_000, monthAverage: 6000))
        }

        @Test func movingInDayModeGoesByOneDay() {
            #expect(HomeCalendar.move(day(2026, 12, 16), mode: .day, by: 1) == day(2026, 12, 17))
            #expect(HomeCalendar.move(day(2026, 12, 1), mode: .day, by: -1) == day(2026, 11, 30))
        }

        @Test func aSwipeStepsTheDayInItsDirectionAndSlidesThatWay() {
            let today = day(2026, 12, 16)
            // A swipe to the left shows the next day, one to the right the previous day.
            let next = HomeCalendar.swipeStep(width: -120, height: 10)
            let previous = HomeCalendar.swipeStep(width: 120, height: 10)
            #expect(next == 1 && previous == -1)
            let later = HomeCalendar.move(today, mode: .day, by: next ?? 0)
            #expect(later == day(2026, 12, 17))
            #expect(HomeCalendar.slidesForward(from: today, to: later))
            #expect(!HomeCalendar.slidesForward(from: today, to: HomeCalendar.move(today, mode: .day, by: previous ?? 0)))
        }

        @Test func shortOrMostlyVerticalDragsAreNoSwipe() {
            #expect(HomeCalendar.swipeStep(width: -30, height: 0) == nil)
            #expect(HomeCalendar.swipeStep(width: -100, height: 90) == nil)
        }

        @Test func marksShowEventsAndChallengesPerDay() {
            let days = HomeCalendar.week(around: day(2026, 12, 16))
            let marks = HomeCalendar.marks(
                for: days,
                hasEvents: { $0 == day(2026, 12, 15) },
                hasChallenges: { $0 == day(2026, 12, 15) || $0 == day(2026, 12, 17) }
            )
            #expect(marks.count == 7)
            #expect(marks[day(2026, 12, 15)] == HomeDayMarks(hasEvents: true, hasChallenges: true))
            #expect(marks[day(2026, 12, 17)] == HomeDayMarks(hasEvents: false, hasChallenges: true))
            #expect(marks[day(2026, 12, 14)]?.isEmpty == true)
        }

        @Test func theDayContentSlidesTowardTheNewDay() {
            #expect(HomeCalendar.slidesForward(from: day(2026, 12, 14), to: day(2026, 12, 15)))
            #expect(!HomeCalendar.slidesForward(from: day(2026, 12, 15), to: day(2026, 12, 14)))
        }
    }
}
