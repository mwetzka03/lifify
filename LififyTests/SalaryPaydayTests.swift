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

extension LififyRuleTests {
    /// A period that starts today (for example on the salary day) must count the day's bookings once.
    @Suite("Startsaldo on the first day of a period")
    @MainActor
    struct PeriodStartDayTests {
        private let now = date(2026, 12, 30, 13)

        private func forecast(_ account: Account, _ entries: [LedgerEntry]) -> PeriodForecast {
            let period = ForecastPeriod(
                start: Calendar.current.startOfDay(for: date(2026, 12, 30)),
                end: Calendar.current.startOfDay(for: date(2027, 1, 28))
            )
            return FinanceService.periodForecast(
                period: period, periods: [period], accounts: [account], entries: entries, holdings: [],
                fixedCosts: [], variableBudgets: [], splits: [], forecasts: [], shopping: [], now: now
            )
        }

        @Test func importPinOfTheStartDayIsNotPartOfTheStartsaldo() async throws {
            try await withTestStore { _ in
                let account = Account(name: "Giro", isMain: true)
                let opening = LedgerEntry(
                    date: date(2026, 12, 1), title: "Startsaldo", amountCents: 100_000, kind: .adjustment,
                    accountID: account.id, createdAt: date(2026, 12, 1)
                )
                let salary = LedgerEntry(date: date(2026, 12, 30, 9), title: "Gehalt", amountCents: 300_000, kind: .income, accountID: account.id)
                let rent = LedgerEntry(date: date(2026, 12, 30, 10), title: "Miete", amountCents: -20_000, kind: .expense, accountID: account.id)
                // The pin is the stand read live: it already holds the day's salary and rent.
                let pin = LedgerEntry(
                    date: date(2026, 12, 30, 12), title: "Saldo", notes: "Typ: Saldo-Korrektur", amountCents: 380_000,
                    kind: .adjustment, accountID: account.id, importFingerprint: ImportBalance.currentFingerprint
                )
                let result = forecast(account, [opening, salary, rent, pin])
                #expect(result.startBalance == 100_000)
                #expect(result.bookedIncome == 300_000)
                #expect(result.startBalance + result.bookedIncome - result.bookedExpenses == 380_000)
            }
        }

        @Test func aBookedSalaryDoesNotHideAnOpenForecast() async throws {
            try await withTestStore { store in
                let account = Account(name: "Giro", isMain: true)
                let salary = IncomeForecast(
                    name: "Gehalt", amountCents: 330_000, accountID: account.id, firstPaymentDate: date(2026, 12, 31), dayOfMonth: 31
                )
                let insurance = IncomeForecast(
                    name: "Versicherung", amountCents: 25_820, accountID: account.id, firstPaymentDate: date(2027, 1, 4), dayOfMonth: 4
                )
                let opening = LedgerEntry(
                    date: date(2026, 12, 1), title: "Startsaldo", amountCents: 100_000, kind: .adjustment,
                    accountID: account.id, createdAt: date(2026, 12, 1)
                )
                let booking = LedgerEntry(date: date(2026, 12, 30, 9), title: "Gehalt", amountCents: 326_621, kind: .income, accountID: account.id)
                IncomeAssignmentStore.assign(entryID: booking.id, to: salary.id)
                let period = ForecastPeriod(
                    start: Calendar.current.startOfDay(for: date(2026, 12, 30)),
                    end: Calendar.current.startOfDay(for: date(2027, 1, 28))
                )
                let result = FinanceService.periodForecast(
                    period: period, periods: [period], accounts: [account], entries: [opening, booking], holdings: [],
                    fixedCosts: [], variableBudgets: [], splits: [], forecasts: [salary, insurance], shopping: [], now: now
                )
                #expect(result.bookedIncome == 326_621)
                #expect(result.openIncome == 25_820)
                #expect(result.income == 326_621 + 25_820)
            }
        }

        @Test func anOverspentBudgetDoesNotUseUpAnotherBudget() async throws {
            try await withTestStore { _ in
                let account = Account(name: "Giro", isMain: true)
                let food = VariableBudget(name: "Essen", monthlyAmountCents: 20_000)
                let leisure = VariableBudget(name: "Freizeit", monthlyAmountCents: 15_000)
                let opening = LedgerEntry(
                    date: date(2026, 12, 1), title: "Startsaldo", amountCents: 100_000, kind: .adjustment,
                    accountID: account.id, createdAt: date(2026, 12, 1)
                )
                let overspent = LedgerEntry(
                    date: date(2026, 12, 30, 9), title: "Essen", amountCents: -25_000, kind: .expense,
                    accountID: account.id, variableBudgetID: food.id
                )
                // An expense without a budget never reduces a budget.
                let loose = LedgerEntry(date: date(2026, 12, 30, 10), title: "Sonst", amountCents: -5_000, kind: .expense, accountID: account.id)
                let period = ForecastPeriod(
                    start: Calendar.current.startOfDay(for: date(2026, 12, 30)),
                    end: Calendar.current.startOfDay(for: date(2027, 1, 28))
                )
                let result = FinanceService.periodForecast(
                    period: period, periods: [period], accounts: [account], entries: [opening, overspent, loose], holdings: [],
                    fixedCosts: [], variableBudgets: [food, leisure], splits: [], forecasts: [], shopping: [], now: now
                )
                #expect(result.remainingVariable == 15_000)
            }
        }

        @Test func openingBalanceOnTheStartDayStaysInTheStartsaldo() async throws {
            try await withTestStore { _ in
                let account = Account(name: "Giro", isMain: true)
                let opening = LedgerEntry(
                    date: date(2026, 12, 30, 0), title: "Startsaldo", amountCents: 100_000, kind: .adjustment,
                    accountID: account.id, createdAt: date(2026, 12, 30, 0)
                )
                let salary = LedgerEntry(
                    date: date(2026, 12, 30, 9), title: "Gehalt", amountCents: 300_000, kind: .income,
                    accountID: account.id, createdAt: date(2026, 12, 30, 9)
                )
                let result = forecast(account, [opening, salary])
                #expect(result.startBalance == 100_000)
                #expect(result.bookedIncome == 300_000)
            }
        }
    }
}
