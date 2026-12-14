import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// The planned transfers.
struct TransferForecastsView: View {
    @State private var forecasts: [TransferForecastRecord] = []
    @State private var showingNew = false
    @State private var edited: TransferForecastRecord?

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
                }
                .contentShape(Rectangle())
                .onTapGesture { edited = forecast }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        TransferForecastStore.remove(id: forecast.id)
                        reload()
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
            .appGlassRow()
        }
        .overlay {
            if forecasts.isEmpty {
                ContentUnavailableView(Strings.Finance.noTransferForecasts, systemImage: "arrow.left.arrow.right")
            }
        }
        .appGlassList()
        .navigationTitle(Strings.Finance.transferForecasts)
        .toolbar { Button { showingNew = true } label: { Image(systemName: "plus") } }
        .onAppear { reload() }
        .sheet(isPresented: $showingNew, onDismiss: { reload() }) { TransferForecastForm(forecast: nil) }
        .sheet(item: $edited, onDismiss: { reload() }) { TransferForecastForm(forecast: $0) }
    }

    /// Reloads the transfers.
    private func reload() {
        forecasts = TransferForecastStore.all().sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }
}

/// Creates or edits a planned transfer.
struct TransferForecastForm: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Account.name) private var accounts: [Account]
    private let existing: TransferForecastRecord?
    @State private var name: String
    @State private var amount: String
    @State private var fromAccountID: UUID?
    @State private var toAccountID: UUID?
    @State private var cadence: Cadence
    @State private var firstDate: Date
    @State private var dueRule: DueRule
    @State private var day: Int

    init(forecast: TransferForecastRecord?) {
        existing = forecast
        _name = State(initialValue: forecast?.name ?? "")
        _amount = State(initialValue: forecast.map { String(format: "%.2f", Double(abs($0.amountCents)) / 100) } ?? "")
        _fromAccountID = State(initialValue: forecast?.fromAccountID)
        _toAccountID = State(initialValue: forecast?.toAccountID)
        _cadence = State(initialValue: forecast?.cadence ?? .monthly)
        _firstDate = State(initialValue: forecast?.firstDate ?? .now)
        _dueRule = State(initialValue: forecast?.dueRule ?? .calendarDay)
        _day = State(initialValue: forecast?.dayOfMonth ?? 1)
    }

    var body: some View {
        NavigationStack {
            AppForm {
                TextField(Strings.General.name, text: $name)
                TextField(Strings.Finance.amount, text: $amount).keyboardType(.decimalPad)
                Picker(Strings.General.from, selection: $fromAccountID) {
                    Text(Strings.General.select).tag(Optional<UUID>.none)
                    ForEach(cashAccounts) { account in
                        Text(account.name).tag(Optional(account.id))
                    }
                }
                Picker(Strings.Finance.to, selection: $toAccountID) {
                    Text(Strings.General.select).tag(Optional<UUID>.none)
                    ForEach(cashAccounts) { account in
                        Text(account.name).tag(Optional(account.id))
                    }
                }
                Picker(Strings.Finance.cadence, selection: $cadence) {
                    ForEach(Cadence.allCases) { Text($0.label).tag($0) }
                }
                AppDateField(title: Strings.Finance.firstTransfer, selection: $firstDate)
                Picker(Strings.Finance.dueRule, selection: $dueRule) {
                    ForEach(DueRule.allCases) { Text($0.label).tag($0) }
                }
                if dueRule == .calendarDay {
                    Stepper("\(Strings.General.day): \(day)", value: $day, in: 1...31)
                }
            }
            .appGlassList()
            .navigationTitle(existing == nil ? Strings.Finance.newTransferForecast : Strings.Finance.editTransferForecast)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Strings.General.cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.General.save2) { save() }
                }
            }
        }
    }

    private var cashAccounts: [Account] {
        accounts.filter { $0.kind != .portfolio && $0.kind != .savingsGroup }
    }

    /// Saves the transfer.
    private func save() {
        guard let cents = Money.cents(from: amount), cents != 0, !name.isEmpty else { return }
        guard let fromAccountID, let toAccountID, fromAccountID != toAccountID else { return }
        var forecast = existing ?? TransferForecastRecord(name: name, amountCents: abs(cents))
        forecast.name = name
        forecast.amountCents = abs(cents)
        forecast.fromAccountID = fromAccountID
        forecast.toAccountID = toAccountID
        forecast.cadence = cadence
        forecast.firstDate = firstDate
        forecast.dueRule = dueRule
        forecast.dayOfMonth = day
        forecast.active = true
        TransferForecastStore.upsert(forecast)
        dismiss()
    }
}
