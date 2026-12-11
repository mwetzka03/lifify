import LififyCore
import LififyFinance
import SwiftData
import SwiftUI

/// A month calendar with each day shaded by its spending; a tap on a day lists its expenses.
struct SpendingCalendarView: View {
    @EnvironmentObject private var filters: FinanceFilterStore
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]
    @Query private var forecasts: [IncomeForecast]
    @Query private var holdings: [PortfolioHolding]
    @State private var month = SpendingCalendar.month(FinanceClock.now, movedBy: 0)
    @State private var selectedDay: Date?

    /// The bookings of the chosen account, or of all accounts; the depot has no spending of its own.
    private var scoped: [LedgerEntry] {
        let list = BookingList(accounts: accounts, entries: entries, forecasts: forecasts, filters: filters)
        return BookingList.filter(entries, period: nil, account: list.account, accounts: accounts, showsDepot: false, query: "")
    }

    var body: some View {
        let scoped = scoped
        let days = SpendingCalendar.days(in: month, entries: scoped)
        List {
            Section {
                monthHeader(total: days.reduce(0) { $0 + $1.cents })
                SpendingMonthGrid(days: days, selectedDay: $selectedDay)
            }
            .appGlassRow()
            if let selectedDay {
                daySection(selectedDay, entries: scoped, total: days.first { Calendar.current.isDate($0.date, inSameDayAs: selectedDay) }?.cents ?? 0)
            }
        }
        .appGlassList()
        .navigationTitle(L("Ausgaben-Kalender", "Spending calendar"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The month name with arrows to the months before and after, and the month's total.
    private func monthHeader(total: Int) -> some View {
        HStack {
            Button { move(by: -1) } label: { Image(systemName: "chevron.left") }
            Spacer()
            VStack(spacing: 2) {
                Text(month.formatted(.dateTime.month(.wide).year())).font(.headline)
                Text(Money.string(cents: -total)).font(.caption).foregroundStyle(.red).monospacedDigit()
            }
            Spacer()
            Button { move(by: 1) } label: { Image(systemName: "chevron.right") }
        }
        .buttonStyle(.borderless)
        .appAccentForeground()
    }

    /// The expenses of the chosen day under its date and total, the same total that colors its cell.
    private func daySection(_ day: Date, entries: [LedgerEntry], total: Int) -> some View {
        let expenses = SpendingCalendar.expenses(on: day, entries: entries)
        return Section {
            if expenses.isEmpty {
                Text(L("Keine Ausgaben an diesem Tag", "No spending on this day")).foregroundStyle(.secondary)
            }
            ForEach(expenses) { entry in
                TransactionRow(entry: entry, accounts: accounts, holdings: holdings, ledgerEntries: entries)
            }
        } header: {
            HStack {
                Text(AppDate.numeric(day))
                Spacer()
                Text(Money.string(cents: -total))
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(total > 0 ? Color.red : Color.secondary)
                    .textCase(nil)
            }
        }
        .appGlassRow()
    }

    /// Shows another month and clears the chosen day.
    private func move(by offset: Int) {
        month = SpendingCalendar.month(month, movedBy: offset)
        selectedDay = nil
    }
}

/// The weekday heads and the day cells of one month.
private struct SpendingMonthGrid: View {
    let days: [SpendingDay]
    @Binding var selectedDay: Date?
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 4) {
            ForEach(Self.weekdaySymbols, id: \.self) { symbol in
                Text(symbol).font(.caption2).foregroundStyle(.secondary)
            }
            ForEach(0..<leadingBlanks, id: \.self) { _ in Color.clear.frame(height: 36) }
            ForEach(days) { day in
                cell(day)
            }
        }
        .padding(.vertical, 4)
    }

    /// The empty cells before the first day, so it falls under its weekday.
    private var leadingBlanks: Int {
        guard let first = days.first else { return 0 }
        let weekday = Calendar.current.component(.weekday, from: first.date)
        return (weekday - Calendar.current.firstWeekday + 7) % 7
    }

    /// The short weekday names, starting with the calendar's first weekday.
    private static var weekdaySymbols: [String] {
        let symbols = Calendar.current.veryShortStandaloneWeekdaySymbols
        let start = Calendar.current.firstWeekday - 1
        return Array(symbols[start...] + symbols[..<start])
    }

    /// One day: its number on a red shade by its spending; a tap selects it.
    private func cell(_ day: SpendingDay) -> some View {
        let isSelected = selectedDay == day.date
        return Button {
            selectedDay = isSelected ? nil : day.date
        } label: {
            Text("\(Calendar.current.component(.day, from: day.date))")
                .font(.callout.monospacedDigit())
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(Color.red.opacity(Self.opacity(day.level)), in: RoundedRectangle(cornerRadius: 8))
                .overlay {
                    if isSelected { RoundedRectangle(cornerRadius: 8).stroke(lineWidth: 2).appAccentForeground() }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(AppDate.numeric(day.date)), \(Money.string(cents: -day.cents))")
    }

    /// The red strength of a shade.
    private static func opacity(_ level: Int) -> Double {
        [0.04, 0.15, 0.3, 0.5, 0.75][min(max(level, 0), 4)]
    }
}
