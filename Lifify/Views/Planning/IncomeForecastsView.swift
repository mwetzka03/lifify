import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// The income overview.
struct IncomeOverviewView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \IncomeForecast.name) private var forecasts: [IncomeForecast]
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]
    @State private var showingNew = false
    @State private var edited: IncomeForecast?
    @State private var selected: LedgerEntry?

    private var incomeEntries: [LedgerEntry] {
        entries.filter { $0.kind == .income && !BookingClassification.isRefund($0) }
    }

    var body: some View {
        List {
            Section {
                if forecasts.isEmpty {
                    Text(Strings.Finance.noIncomeForecastsYet)
                        .foregroundStyle(.secondary)
                }
                ForEach(forecasts) { forecast in
                    forecastRow(forecast)
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                context.delete(forecast)
                                try? context.save()
                            } label: {
                                Label(Strings.General.delete, systemImage: "trash")
                            }
                        }
                        .swipeActions(edge: .leading, allowsFullSwipe: false) {
                            Button { edited = forecast } label: {
                                Label(Strings.General.edit, systemImage: "pencil")
                            }
                            .appAccentTint()
                        }
                }
                Button {
                    showingNew = true
                } label: {
                    Label(Strings.Finance.addForecast, systemImage: "plus")
                }
            } header: {
                Text(Strings.Finance.incomeForecasts)
            }
            .appGlassRow()
            Section(Strings.General.transactions) {
                if incomeEntries.isEmpty {
                    Text(Strings.Finance.noIncomeYet)
                        .foregroundStyle(.secondary)
                }
                ForEach(incomeEntries) { entry in
                    Button { selected = entry } label: { TransactionRow(entry: entry, ledgerEntries: entries) }
                        .buttonStyle(.plain)
                }
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(Strings.Finance.income)
        .sheet(isPresented: $showingNew) { IncomeForecastForm(forecast: nil) }
        .sheet(item: $edited) { IncomeForecastForm(forecast: $0) }
        .sheet(item: $selected) { TransactionDetailView(entry: $0) }
    }

    /// One forecast row.
    private func forecastRow(_ forecast: IncomeForecast) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(forecast.name)
                Text("\(forecast.cadence.label) · \(forecast.dueRule.label)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(Money.string(cents: abs(forecast.amountCents)))
                .foregroundStyle(.green)
        }
    }
}

/// The income forecasts.
struct IncomeForecastsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \IncomeForecast.name) private var forecasts: [IncomeForecast]
    @State private var showingNew = false
    @State private var edited: IncomeForecast?

    var body: some View {
        List {
            ForEach(forecasts) { forecast in
                HStack {
                    VStack(alignment: .leading) {
                        Text(forecast.name)
                        Text("\(forecast.cadence.label) · \(forecast.dueRule.label)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(Money.string(cents: abs(forecast.amountCents)))
                        .foregroundStyle(.green)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        context.delete(forecast)
                        try? context.save()
                    } label: {
                        Label(Strings.General.delete, systemImage: "trash")
                    }
                }
                .swipeActions(edge: .leading, allowsFullSwipe: false) {
                    Button { edited = forecast } label: {
                        Label(Strings.General.edit, systemImage: "pencil")
                    }
                    .appAccentTint()
                }
            }
        }
        .overlay {
            if forecasts.isEmpty {
                ContentUnavailableView(Strings.Finance.noIncomeForecasts, systemImage: "calendar.badge.plus")
            }
        }
        .appGlassList()
        .navigationTitle(Strings.Finance.incomeForecasts)
        .toolbar { Button { showingNew = true } label: { Image(systemName: "plus") } }
        .sheet(isPresented: $showingNew) { IncomeForecastForm(forecast: nil) }
        .sheet(item: $edited) { IncomeForecastForm(forecast: $0) }
    }
}

/// Creates or edits an income forecast.
struct IncomeForecastForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.name) private var accounts: [Account]
    private let existing: IncomeForecast?
    @State private var name: String
    @State private var amount: String
    @State private var accountID: UUID?
    @State private var cadence: Cadence
    @State private var firstDate: Date
    @State private var dueRule: DueRule
    @State private var day: Int

    init(forecast: IncomeForecast?) {
        existing = forecast
        _name = State(initialValue: forecast?.name ?? "")
        _amount = State(initialValue: forecast.map { String(format: "%.2f", Double($0.amountCents) / 100) } ?? "")
        _accountID = State(initialValue: forecast?.accountID)
        _cadence = State(initialValue: forecast?.cadence ?? .monthly)
        _firstDate = State(initialValue: forecast?.firstPaymentDate ?? .now)
        _dueRule = State(initialValue: forecast?.dueRule ?? .calendarDay)
        _day = State(initialValue: forecast?.dayOfMonth ?? 1)
    }

    var body: some View {
        NavigationStack {
            AppForm {
                TextField(Strings.General.name, text: $name)
                TextField(Strings.Finance.amount, text: $amount).keyboardType(.decimalPad)
                Picker(Strings.General.account, selection: $accountID) {
                    Text(Strings.Finance.none).tag(Optional<UUID>.none)
                    ForEach(accounts.filter { $0.kind != .portfolio && $0.kind != .savingsGroup }) {
                        Text($0.name).tag(Optional($0.id))
                    }
                }
                Picker(Strings.Finance.cadence, selection: $cadence) {
                    ForEach(Cadence.allCases) { Text($0.label).tag($0) }
                }
                AppDateField(title: Strings.Finance.firstPayment, selection: $firstDate)
                Picker(Strings.Finance.dueRule, selection: $dueRule) {
                    ForEach(DueRule.allCases) { Text($0.label).tag($0) }
                }
                if dueRule == .calendarDay {
                    Stepper("\(Strings.General.day): \(day)", value: $day, in: 1...31)
                }
            }
            .appGlassList()
            .navigationTitle(existing == nil ? Strings.Finance.newIncomeForecast : Strings.Finance.editIncomeForecast)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Strings.General.cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.General.save2) { save() }
                }
            }
        }
    }

    /// Saves the forecast.
    private func save() {
        guard let cents = Money.cents(from: amount), !name.isEmpty else { return }
        let forecast = existing ?? IncomeForecast(name: name, amountCents: abs(cents))
        forecast.name = name
        forecast.amountCents = abs(cents)
        forecast.accountID = accountID
        forecast.cadence = cadence
        forecast.firstPaymentDate = firstDate
        forecast.dueRule = dueRule
        forecast.dayOfMonth = day
        if existing == nil { context.insert(forecast) }
        try? context.save()
        dismiss()
    }
}
