import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// The savings plans.
struct SavingsPlansView: View {
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var filters: FinanceFilterStore
    @Query(sort: \Account.name) private var accounts: [Account]
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]
    @Query private var forecasts: [IncomeForecast]
    @State private var plans: [SavingsPlanRecord] = []
    @State private var editedPlan: SavingsPlanRecord?
    @State private var testedPlan: SavingsPlanRecord?

    var body: some View {
        List {
            totalsSection
            if plans.isEmpty {
                Text(Strings.Finance.noSavingsPlans)
                    .foregroundStyle(.secondary)
                    .appGlassRow()
            } else {
                ForEach(plans) { plan in
                    savingsPlanRow(plan, accounts: accounts, onEdit: { editedPlan = $0 }, onTest: { testedPlan = $0 }, onDelete: { delete($0) })
                        .appGlassRow()
                }
            }
            executionsSection
        }
        .appGlassList()
        .navigationTitle(Strings.Finance.savingsPlans)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: reload)
        .sheet(item: $editedPlan) { plan in
            SavingsPlanEditor(plan: plan) { saved in
                SavingsPlanStore.upsert(saved)
                SavingsPlanFixedCosts.sync(context: context)
                reload()
            }
        }
        .sheet(item: $testedPlan) { plan in
            SavingsPlanWhatIfView(plan: plan) { applied in
                SavingsPlanStore.upsert(applied)
                SavingsPlanFixedCosts.sync(context: context)
                reload()
            }
        }
    }

    /// What all active plans cost per week and per month.
    private var totalsSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text(Strings.Finance.allActiveSavingsPlans)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                HStack {
                    total(Strings.Finance.perWeek, cents: SavingsPlanFixedCosts.weeklyCostCents(of: plans), alignment: .leading)
                    Spacer()
                    total(Strings.Finance.perMonth, cents: SavingsPlanFixedCosts.monthlyCostCents(of: plans), alignment: .trailing)
                }
                Text(CalendarService.savingsPlanScheduleText(cadence: .weekly))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        }
        .appGlassRow()
    }

    /// One total with its caption.
    private func total(_ title: String, cents: Int, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(Money.string(cents: cents))
                .font(.title3.weight(.semibold))
        }
    }

    /// The savings plan executions booked in the selected period.
    private var executionsSection: some View {
        Section {
            if bookedExecutions.isEmpty {
                Text(Strings.Finance.thereIsNoExecutionInThis)
                    .foregroundStyle(.secondary)
            }
            ForEach(bookedExecutions) { entry in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.title)
                        Text(AppDate.numeric(entry.date))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(Money.string(cents: abs(entry.amountCents)))
                }
            }
        } header: {
            Text(Strings.Finance.bookedSavingsPlans)
        }
        .appGlassRow()
    }

    /// The bookings of savings plan executions in the selected period, newest first.
    private var bookedExecutions: [LedgerEntry] {
        let periods = FinancePeriods.all(entries: entries, forecasts: forecasts, accounts: accounts)
        guard let period = filters.period(in: periods) else { return [] }
        return entries
            .filter { BookingClassification.isSavingsPlan($0) && period.contains($0.date) }
            .sorted { $0.date > $1.date }
    }

    /// Reloads the plans.
    private func reload() {
        SavingsPlanRunner.bookDue(context: context)
        SavingsPlanFixedCosts.sync(context: context)
        plans = SavingsPlanStore.all()
    }

    /// Deletes a plan.
    private func delete(_ plan: SavingsPlanRecord) {
        SavingsPlanStore.remove(id: plan.id)
        SavingsPlanFixedCosts.sync(context: context)
        plans = SavingsPlanStore.all()
    }
}

/// A plan's name and schedule.
private struct SavingsPlanLabel: View {
    let plan: SavingsPlanRecord
    var checkingName: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(plan.name)
                Spacer()
                Text(Money.string(cents: plan.amountCents))
                    .foregroundStyle(.primary)
            }
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var subtitle: String {
        let account = checkingName.isEmpty ? Strings.Finance.checkingAccount : checkingName
        if let next = plan.nextExecution() {
            return "\(plan.cadence.label) · \(Strings.Finance.next) \(AppDate.numeric(next)) · \(account)"
        }
        return "\(plan.cadence.label) · \(Strings.Finance.last) \(AppDate.numeric(plan.lastExecution)) · \(account)"
    }
}

/// One plan row with its actions.
@MainActor
private func savingsPlanRow(
    _ plan: SavingsPlanRecord,
    accounts: [Account],
    onEdit: @escaping @MainActor (SavingsPlanRecord) -> Void,
    onTest: @escaping @MainActor (SavingsPlanRecord) -> Void,
    onDelete: @escaping @MainActor (SavingsPlanRecord) -> Void
) -> some View {
    SavingsPlanLabel(
        plan: plan,
        checkingName: accounts.first { $0.id == plan.checkingAccountID }?.name ?? ""
    )
    .contextMenu {
        Button(Strings.General.edit) { onEdit(plan) }
        Button(Strings.Finance.whatIf) { onTest(plan) }
        Button(Strings.General.delete, role: .destructive) { onDelete(plan) }
    }
    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
        Button(role: .destructive) { onDelete(plan) } label: {
            Label(Strings.General.delete, systemImage: "trash")
        }
    }
    .swipeActions(edge: .leading, allowsFullSwipe: false) {
        Button { onEdit(plan) } label: {
            Label(Strings.General.edit, systemImage: "pencil")
        }
        .appAccentTint()
        Button { onTest(plan) } label: {
            Label(Strings.Finance.whatIf, systemImage: "wand.and.stars")
        }
    }
}

/// Edits a plan.
private struct SavingsPlanEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Account.name) private var accounts: [Account]
    @State private var name: String
    @State private var amount: String
    @State private var cadence: Cadence
    @State private var checkingAccountID: UUID
    @State private var lastExecution: Date
    private let plan: SavingsPlanRecord
    private let onSave: (SavingsPlanRecord) -> Void

    init(plan: SavingsPlanRecord, onSave: @escaping (SavingsPlanRecord) -> Void) {
        self.plan = plan
        self.onSave = onSave
        _name = State(initialValue: plan.name)
        _amount = State(initialValue: String(format: "%.2f", Double(plan.amountCents) / 100))
        _cadence = State(initialValue: plan.cadence)
        _checkingAccountID = State(initialValue: plan.checkingAccountID)
        _lastExecution = State(initialValue: plan.lastExecution)
    }

    private var debitAccounts: [Account] {
        accounts.filter { $0.kind != .portfolio && $0.kind != .savingsGroup }
    }

    var body: some View {
        NavigationStack {
            AppForm {
                TextField(Strings.General.name, text: $name)
                TextField(Strings.Finance.amount, text: $amount)
                    .keyboardType(.decimalPad)
                Picker(Strings.Finance.cadence, selection: $cadence) {
                    ForEach(Cadence.allCases) { Text($0.label).tag($0) }
                }
                Picker(Strings.Finance.debitAccount, selection: $checkingAccountID) {
                    ForEach(debitAccounts) { account in
                        Text(account.name).tag(account.id)
                    }
                }
                DatePicker(Strings.Finance.lastExecution, selection: $lastExecution, displayedComponents: .date)
            }
            .appGlassList()
            .navigationTitle(Strings.Finance.editSavingsPlan)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear(perform: fillDefaultAccount)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.General.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.General.save2) { save() }
                }
            }
        }
    }

    /// Fills the default checking account.
    private func fillDefaultAccount() {
        if debitAccounts.contains(where: { $0.id == checkingAccountID }) { return }
        if let preferred = TradeAccountPreference.accountID(),
           debitAccounts.contains(where: { $0.id == preferred }) {
            checkingAccountID = preferred
            return
        }
        if let first = debitAccounts.first {
            checkingAccountID = first.id
        }
    }

    /// Saves the plan.
    private func save() {
        guard let cents = Money.cents(from: amount), cents > 0 else { return }
        guard debitAccounts.contains(where: { $0.id == checkingAccountID }) else { return }
        var updated = plan
        updated.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.amountCents = cents
        updated.cadenceRaw = cadence.rawValue
        updated.checkingAccountID = checkingAccountID
        updated.active = true
        updated.lastExecution = lastExecution
        onSave(updated)
        dismiss()
    }
}
