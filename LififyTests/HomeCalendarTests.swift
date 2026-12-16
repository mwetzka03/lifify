import Foundation
import LififyCore
import LififyFinance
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

        @Test func homeOpensInDayMode() {
            #expect(HomeCalendarMode.default == .day)
            #expect(HomeCalendarMode.allCases == [.day, .week, .month])
        }

        @Test func movingInDayModeGoesByOneDay() {
            #expect(HomeCalendar.move(day(2026, 12, 16), mode: .day, by: 1) == day(2026, 12, 17))
            #expect(HomeCalendar.move(day(2026, 12, 1), mode: .day, by: -1) == day(2026, 11, 30))
        }

        @Test func theHomePeriodLabelFollowsTheChosenPeriodType() {
            let periods = [
                ForecastPeriod(start: day(2026, 11, 28), end: day(2026, 12, 27)),
                ForecastPeriod(start: day(2026, 12, 28), end: day(2027, 1, 27))
            ]
            let salary = DashboardPeriodMode.salaryPeriod.rawValue
            let month = DashboardPeriodMode.calendarMonth.rawValue
            // Salary periods: the period that holds the selected day, also when browsing.
            #expect(HomePeriodTitle.label(for: day(2026, 12, 16), mode: salary, periods: periods)
                == AppDate.range(from: day(2026, 11, 28), to: day(2026, 12, 27)))
            #expect(HomePeriodTitle.label(for: day(2026, 12, 30), mode: salary, periods: periods)
                == AppDate.range(from: day(2026, 12, 28), to: day(2027, 1, 27)))
            // Calendar months, or no period for the day: month and year.
            #expect(HomePeriodTitle.label(for: day(2026, 12, 16), mode: month, periods: periods) == AppDate.monthYear(day(2026, 12, 16)))
            #expect(HomePeriodTitle.label(for: day(2025, 3, 3), mode: salary, periods: periods) == AppDate.monthYear(day(2025, 3, 3)))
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
