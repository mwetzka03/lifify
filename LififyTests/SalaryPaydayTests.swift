import Foundation
import LififyCore
import LififyFinance
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The salary period starts on the day the salary was really booked, within a window around the plan.
    @Suite("Salary pay days")
    @MainActor
    struct SalaryPaydayTests {
        private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
            Calendar.current.startOfDay(for: date(year, month, day))
        }

        /// A salary planned for the 28th of each month.
        private var salary: IncomeForecast {
            IncomeForecast(name: "Gehalt", amountCents: 300_000, firstPaymentDate: date(2026, 1, 28), dayOfMonth: 28)
        }

        private func periods(booked: [Date]) -> [ForecastPeriod] {
            FinanceService.forecastPeriods(
                primary: salary, earliest: date(2026, 2, 1), latest: date(2026, 5, 30), bookedPayments: booked
            )
        }

        @Test func periodStartsOnTheRealDayWhenSalaryComesEarly() {
            let result = periods(booked: [day(2026, 3, 25)])
            #expect(result.contains { $0.start == day(2026, 3, 25) })
            #expect(!result.contains { $0.start == day(2026, 3, 28) })
        }

        @Test func periodStartsOnTheRealDayWhenSalaryComesLate() {
            let result = periods(booked: [day(2026, 4, 2)])
            #expect(result.contains { $0.start == day(2026, 4, 2) })
        }

        @Test func withoutRealBookingThePlanHolds() {
            #expect(periods(booked: []) == FinanceService.forecastPeriods(
                primary: salary, earliest: date(2026, 2, 1), latest: date(2026, 5, 30)
            ))
            #expect(periods(booked: []).contains { $0.start == day(2026, 3, 28) })
        }

        @Test func periodsStayWithoutGapsAndOverlaps() {
            let result = periods(booked: [day(2026, 2, 26), day(2026, 3, 31), day(2026, 4, 28)])
            for (current, next) in zip(result, result.dropFirst()) {
                #expect(days(1, after: current.end) == next.start)
            }
        }

        @Test func bookingFarFromThePlanIsIgnored() {
            let planned = [day(2026, 3, 28), day(2026, 4, 28)]
            #expect(SalaryPaydays.adjust(planned: planned, booked: [day(2026, 4, 14)]) == planned)
        }

        @Test func onlyTheFirstPaymentPerPlannedDayCounts() {
            let planned = [day(2026, 3, 28), day(2026, 4, 28)]
            // A bonus after the salary moves nothing.
            #expect(SalaryPaydays.adjust(planned: planned, booked: [day(2026, 3, 27), day(2026, 3, 30)])
                == [day(2026, 3, 27), day(2026, 4, 28)])
            // Known limit: an assigned payment before the salary starts the period.
            #expect(SalaryPaydays.adjust(planned: planned, booked: [day(2026, 3, 20), day(2026, 3, 28)])
                == [day(2026, 3, 20), day(2026, 4, 28)])
        }

        @Test func closePlannedDaysNeverCross() {
            let planned = (0..<3).map { days($0 * 7, after: day(2026, 3, 1)) }
            let adjusted = SalaryPaydays.adjust(planned: planned, booked: [day(2026, 3, 6), day(2026, 3, 9)])
            #expect(adjusted == adjusted.sorted())
            #expect(Set(adjusted).count == adjusted.count)
        }

        @Test func onlyAssignedPastSalaryBookingsCount() async throws {
            try await withTestStore { store in
                let forecast = salary
                let other = IncomeForecast(name: "Nebenjob", amountCents: 10_000, firstPaymentDate: date(2026, 1, 5), dayOfMonth: 5)
                store.context.insert(forecast)
                store.context.insert(other)
                @MainActor func entry(_ when: Date, assign: IncomeForecast?, kind: LedgerKind = .income) -> LedgerEntry {
                    let entry = LedgerEntry(date: when, title: "Gehalt", amountCents: 300_000, kind: kind)
                    store.context.insert(entry)
                    if let assign { IncomeAssignmentStore.assign(entryID: entry.id, to: assign.id) }
                    return entry
                }
                let entries = [
                    entry(date(2026, 3, 27), assign: forecast),
                    entry(date(2026, 3, 20), assign: nil),
                    entry(date(2026, 3, 21), assign: other),
                    entry(date(2026, 3, 22), assign: forecast, kind: .expense),
                    entry(date(2026, 4, 20), assign: forecast)
                ]
                let booked = SalaryPaydays.bookedDays(for: forecast, entries: entries, now: date(2026, 4, 1))
                #expect(booked == [day(2026, 3, 27)])
            }
        }
    }
}
