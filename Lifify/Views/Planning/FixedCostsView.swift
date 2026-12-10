import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// The fixed costs.
struct FixedCostsView: View {
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var filters: FinanceFilterStore
    @Query(sort: \FixedCost.name) private var costs: [FixedCost]
    @Query(sort: \Account.name) private var accounts: [Account]
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]
    @Query private var forecasts: [IncomeForecast]
    @State private var edited: FixedCost?
    @State private var selected: FixedCost?
    @State private var showingNew = false
    @State private var savingsPlans: [SavingsPlanRecord] = []

    private var periods: [ForecastPeriod] {
        FinancePeriods.all(entries: entries, forecasts: forecasts, accounts: accounts)
    }

    private var filterAccounts: [Account] {
        accounts.filter { $0.kind != .savingsGroup }
    }

    private var selectedAccount: Account? {
        filters.account(in: filterAccounts)
    }

    private var regularCosts: [FixedCost] {
        costs.filter { !SavingsPlanFixedCosts.isSavingsCost($0) }
    }

    private var savingsCosts: [FixedCost] {
        FixedCostScope.applicable(
            costs: costs.filter { SavingsPlanFixedCosts.isSavingsCost($0) },
            account: selectedAccount,
            showsDepot: filters.showsDepot,
            includeHousehold: false
        )
    }

    private var activeSavingsPlans: [SavingsPlanRecord] {
        savingsPlans.filter(\.active)
    }

    var body: some View {
        List {
            SubscriptionSuggestionSection(entries: entries, costs: costs)
            if !regularCosts.isEmpty {
                Section {
                    NavigationLink(value: FinanceRoute.fixedCostYear) {
                        yearRow
                    }
                }
                .appGlassRow()
            }
            Section {
                if !activeSavingsPlans.isEmpty || !savingsCosts.isEmpty {
                    NavigationLink(value: FinanceRoute.savingsPlans) {
                        savingsSummaryRow
                    }
                }
                ForEach(regularCosts) { cost in
                    costRow(cost)
                }
                .onDelete { offsets in
                    offsets.map { regularCosts[$0] }.forEach(delete)
                }
            } header: {
                if let period = filters.period(in: periods) {
                    Text("\(L("Offen im Zeitraum", "Open in")) \(AppDate.range(from: period.start, to: period.end))")
                }
            }
            .appGlassRow()
        }
        .overlay {
            if regularCosts.isEmpty && savingsCosts.isEmpty && activeSavingsPlans.isEmpty {
                ContentUnavailableView(L("Keine Fixkosten", "No fixed costs"), systemImage: "repeat")
            }
        }
        .appGlassList()
        .navigationTitle(L("Fixkosten", "Fixed costs"))
        .toolbar {
            Button { showingNew = true } label: { Image(systemName: "plus") }
        }
        .sheet(isPresented: $showingNew) { FixedCostForm(cost: nil) }
        .sheet(item: $edited) { FixedCostForm(cost: $0) }
        .sheet(item: $selected) { FixedCostDetailView(cost: $0) }
        .onAppear {
            SavingsPlanFixedCosts.sync(context: context)
            savingsPlans = SavingsPlanStore.all()
        }
    }

    /// The yearly total of the running costs; it opens the list per year.
    private var yearRow: some View {
        LabeledContent {
            Text(Money.string(cents: -FixedCostYear.total(FixedCostYear.lines(costs: costs))))
                .foregroundStyle(.red)
                .monospacedDigit()
        } label: {
            Label(L("Pro Jahr", "Per year"), systemImage: "calendar")
        }
    }

    /// One cost row.
    private func costRow(_ cost: FixedCost) -> some View {
        let savings = SavingsPlanFixedCosts.isSavingsCost(cost)
        return Button {
            selected = cost
        } label: {
            HStack {
                AppSymbolImage(name: savings ? BookingCategory.savingsPlan.systemImage : IconPreferenceStore.icon(for: cost.id, fallback: "repeat"))
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(savings ? SavingsPlanFixedCosts.planName(inFixedCostName: cost.name) : cost.name)
                        .foregroundStyle(.primary)
                    Text(detail(for: cost))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(Money.string(cents: -abs(cost.amountCents)))
                    .foregroundStyle(.red)
            }
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button {
                edited = cost
            } label: {
                Label(L("Bearbeiten", "Edit"), systemImage: "pencil")
            }
            .appAccentTint()
        }
    }

    /// Describes a cost.
    private func detail(for cost: FixedCost) -> String {
        guard cost.isActive else {
            return "\(cost.cadence.label) · \(L("Beendet", "Ended"))"
        }
        let next = FinanceService.nextChargeDate(for: cost, entries: entries)
        let nextText = next.map { "\(L("Nächste", "Next")) \(AppDate.numeric($0))" }
            ?? L("Keine weitere Abbuchung", "No further debit")
        let open = openCount(for: cost)
        let openText = open == 1 ? L("1 offen", "1 open") : "\(open) \(L("offen", "open"))"
        if SavingsPlanFixedCosts.isSavingsCost(cost) {
            return "\(cost.cadence.label) · \(nextText) · \(openText)"
        }
        return "\(cost.cadence.label) · \(cost.dueRule.label) · \(nextText) · \(openText)"
    }

    /// Counts a cost's open charges.
    private func openCount(for cost: FixedCost) -> Int {
        guard let period = filters.period(in: periods) else { return 0 }
        return FinanceService.openChargeCount(
            for: cost,
            entries: entries,
            from: period.start,
            through: period.end
        )
    }

    private var savingsSummaryRow: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: BookingCategory.savingsPlan.systemImage)
                .frame(width: 28)
                .foregroundStyle(.primary)
            VStack(alignment: .leading, spacing: 8) {
                Text(L("Sparpläne", "Savings plans"))
                    .foregroundStyle(.primary)
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("Pro Woche", "Per week"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(Money.string(cents: SavingsPlanFixedCosts.weeklyCostCents(of: activeSavingsPlans)))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                    }
                    Spacer(minLength: 8)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(L("Pro Monat", "Per month"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(Money.string(cents: SavingsPlanFixedCosts.monthlyCostCents(of: activeSavingsPlans)))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                    }
                }
                Text(CalendarService.savingsPlanScheduleText(cadence: .weekly))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    /// Deletes a cost.
    private func delete(_ cost: FixedCost) {
        SavingsPlanFixedCosts.removePlan(for: cost)
        IconPreferenceStore.remove(for: cost.id)
        FixedCostFromBooking.forget(costID: cost.id)
        ContractTermsStore.set(nil, for: cost.id)
        context.delete(cost)
        try? context.save()
    }
}

/// Creates or edits a cost.
struct FixedCostForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    private let existing: FixedCost?
    @State private var draft: FixedCostDraft

    init(cost: FixedCost?) {
        existing = cost
        _draft = State(initialValue: FixedCostDraft(cost: cost))
    }

    var body: some View {
        NavigationStack {
            AppForm {
                FixedCostFields(draft: $draft)
                if !draft.isManaged {
                    ContractTermsFields(draft: $draft)
                }
            }
            .appGlassList()
            .navigationTitle(existing == nil ? L("Neue Fixkosten", "New fixed cost") : L("Fixkosten bearbeiten", "Edit fixed cost"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("Abbrechen", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Speichern", "Save")) {
                        guard draft.save(into: existing, context: context) != nil else { return }
                        Task { await ContractTermsStore.scheduleReminders(costs: (try? context.fetch(FetchDescriptor<FixedCost>())) ?? []) }
                        dismiss()
                    }
                    .disabled(!draft.isComplete)
                }
            }
        }
    }
}

/// The input fields of a fixed cost, shared by every form that creates or edits one.
struct FixedCostFields: View {
    @Binding var draft: FixedCostDraft
    @Query(sort: \Account.name) private var accounts: [Account]

    var body: some View {
        TextField(L("Name", "Name"), text: $draft.name)
        TextField(L("Betrag", "Amount"), text: $draft.amountText).keyboardType(.decimalPad)
        SymbolPicker(title: L("Symbol", "Icon"), selection: $draft.icon)
        Picker(L("Konto", "Account"), selection: $draft.accountID) {
            Text(L("Keins", "None")).tag(Optional<UUID>.none)
            ForEach(accounts.filter { $0.kind != .portfolio && $0.kind != .savingsGroup }) {
                Text($0.name).tag(Optional($0.id))
            }
        }
        Picker(L("Rhythmus", "Cadence"), selection: $draft.cadence) {
            ForEach(Cadence.allCases) { Text($0.label).tag($0) }
        }
        if draft.isManaged {
            Text(CalendarService.savingsPlanScheduleText(cadence: draft.cadence))
                .font(.caption)
                .foregroundStyle(.secondary)
        } else {
            AppDateField(title: L("Erste Fälligkeit", "First due date"), selection: $draft.firstDate)
            Picker(L("Fälligkeitsregel", "Due rule"), selection: $draft.dueRule) {
                ForEach(DueRule.allCases) { Text($0.label).tag($0) }
            }
            if draft.dueRule == .calendarDay {
                Stepper("\(L("Tag", "Day")): \(draft.day)", value: $draft.day, in: 1...31)
            }
        }
        Toggle(L("Aktiv", "Active"), isOn: $draft.isActive)
    }
}
