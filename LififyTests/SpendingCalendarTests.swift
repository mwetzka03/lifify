import Foundation
import LififyCore
import LififyFinance
import Testing

extension LififyRuleTests {
    /// The month calendar shaded by each day's spending.
    @Suite("Spending calendar")
    @MainActor
    struct SpendingCalendarTests {
        @Test func eachDayOfTheMonthCarriesItsExpensesAfterRefunds() async throws {
            try await withTestStore { _ in
                let shoes = LedgerEntry(date: date(2026, 2, 3), title: "Schuhe", amountCents: -8_000, kind: .expense)
                let refund = LedgerEntry(date: date(2026, 2, 10), title: "Erstattung", amountCents: 3_000, kind: .income)
                let entries = [
                    shoes, refund,
                    LedgerEntry(date: date(2026, 2, 3), title: "Bäcker", amountCents: -500, kind: .expense),
                    LedgerEntry(date: date(2026, 2, 5), title: "Lohn", amountCents: 250_000, kind: .income),
                    LedgerEntry(date: date(2026, 3, 1), title: "März", amountCents: -900, kind: .expense)
                ]
                RefundLinkStore.link(refundID: refund.id, to: shoes.id)
                let days = SpendingCalendar.days(in: date(2026, 2, 14), entries: entries)
                #expect(days.count == 28)
                #expect(days[2].cents == 5_500)
                #expect(days[4].cents == 0)
                #expect(days[9].cents == 0)
                #expect(days.reduce(0) { $0 + $1.cents } == 5_500)
                #expect(SpendingCalendar.expenses(on: date(2026, 2, 3), entries: entries).count == 2)
            }
        }

        @Test func shadesFollowTheQuartilesOfTheSpendingDays() {
            let marks = SpendingCalendar.quartiles([100, 200, 300, 400, 100_000])
            #expect(marks == [200, 300, 400])
            #expect(SpendingCalendar.level(0, marks: marks) == 0)
            #expect(SpendingCalendar.level(100, marks: marks) == 1)
            #expect(SpendingCalendar.level(300, marks: marks) == 2)
            #expect(SpendingCalendar.level(400, marks: marks) == 3)
            #expect(SpendingCalendar.level(100_000, marks: marks) == 4)
            #expect(SpendingCalendar.level(50, marks: SpendingCalendar.quartiles([50])) == 1)
        }

        @Test func monthsMoveToTheirFirstDay() {
            let next = SpendingCalendar.month(date(2026, 1, 31), movedBy: 1)
            #expect(Calendar.current.dateComponents([.year, .month, .day], from: next) == DateComponents(year: 2026, month: 2, day: 1))
        }
    }
}
