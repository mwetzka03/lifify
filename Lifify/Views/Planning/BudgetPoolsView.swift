import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// The budget pools.
struct BudgetPoolsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \BudgetPool.name) private var pools: [BudgetPool]
    @Query private var splits: [TransactionSplit]
    @State private var showingNew = false
    @State private var edited: BudgetPool?

    var body: some View {
        List {
            ForEach(pools) { pool in
                let key = CalendarService.periodKey(for: .now, pool: pool)
                let spent = FinanceService.poolSpent(pool: pool, periodKey: key, splits: splits)
                let carry = FinanceService.poolCarry(pool: pool, currentPeriodKey: key, splits: splits)
                NavigationLink {
                    BudgetPoolDetailView(pool: pool)
                } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text(pool.name)
                            if pool.isScalable { Image(systemName: "arrow.triangle.2.circlepath").appAccentForeground() }
                            Spacer()
                            Text(Money.string(cents: pool.amountCents + carry - spent))
                        }
                        Text("\(pool.periodMode.label) · \(key)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if pool.isScalable {
                            Text("\(Strings.Finance.carryover): \(Money.string(cents: carry))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        BudgetPayeeRules.remove(for: pool.id, owner: .budgetPool)
                        context.delete(pool)
                        try? context.save()
                    } label: {
                        Label(Strings.General.delete, systemImage: "trash")
                    }
                }
                .swipeActions(edge: .leading, allowsFullSwipe: false) {
                    Button { edited = pool } label: {
                        Label(Strings.General.edit, systemImage: "pencil")
                    }
                    .appAccentTint()
                }
                .appGlassRow()
            }
        }
        .overlay {
            if pools.isEmpty {
                ContentUnavailableView(Strings.Finance.noBudgetPools, systemImage: "tray.full")
            }
        }
        .appGlassList()
        .navigationTitle(Strings.Finance.budgetPools)
        .toolbar { Button { showingNew = true } label: { Image(systemName: "plus") } }
        .sheet(isPresented: $showingNew) { BudgetPoolForm(pool: nil) }
        .sheet(item: $edited) { BudgetPoolForm(pool: $0) }
    }
}

/// Details of a pool.
private struct BudgetPoolDetailView: View {
    @Environment(\.modelContext) private var context
    @Query private var splits: [TransactionSplit]
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]
    let pool: BudgetPool
    @State private var showingBooking = false
    @State private var editedEntry: LedgerEntry?

    var body: some View {
        let key = CalendarService.periodKey(for: .now, pool: pool)
        let spent = FinanceService.poolSpent(pool: pool, periodKey: key, splits: splits)
        let carry = FinanceService.poolCarry(pool: pool, currentPeriodKey: key, splits: splits)
        let remaining = pool.amountCents + carry - spent
        List {
            Section {
                LabeledContent(Strings.General.budget, value: Money.string(cents: pool.amountCents))
                LabeledContent(Strings.General.period, value: pool.periodMode.label)
                LabeledContent(Strings.Finance.current, value: key)
                LabeledContent(Strings.General.spent, value: Money.string(cents: spent))
                if pool.isScalable {
                    LabeledContent(Strings.Finance.carryover, value: Money.string(cents: carry))
                }
                LabeledContent(Strings.Finance.remaining, value: Money.string(cents: remaining))
                LabeledContent(Strings.Finance.scalable, value: pool.isScalable ? Strings.Finance.yes : Strings.Finance.no)
            }
            .appGlassRow()
            Section {
                if assignedEntries.isEmpty {
                    Text(Strings.Finance.nothingIsAssignedInThisPeriod)
                        .foregroundStyle(.secondary)
                }
                ForEach(assignedEntries) { entry in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.title)
                            Text(AppDate.numeric(entry.date))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(Money.string(cents: assignedAmount(entry)))
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            unlink(entry)
                        } label: {
                            Label(Strings.Finance.unlink, systemImage: "link.badge.minus")
                        }
                    }
                    .swipeActions(edge: .leading, allowsFullSwipe: false) {
                        Button { editedEntry = entry } label: {
                            Label(Strings.General.edit, systemImage: "pencil")
                        }
                        .appAccentTint()
                    }
                }
            } header: {
                InfoHeader(Strings.General.transactions, info: Strings.Finance.theseAreTheBookingsAssignedTo)
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(pool.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showingBooking = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel(Strings.Finance.assignTransaction)
            }
        }
        .sheet(isPresented: $showingBooking) {
            PoolBookingPicker(pool: pool)
        }
        .sheet(item: $editedEntry) { TransactionFormView(entry: $0, splits: splits) }
    }

    /// Removes a booking from the pool.
    private func unlink(_ entry: LedgerEntry) {
        splits
            .filter { $0.transactionID == entry.id && $0.kind == .budgetPool && $0.targetID == pool.id }
            .forEach { context.delete($0) }
        try? context.save()
    }

    private var periodSplits: [TransactionSplit] {
        let key = CalendarService.periodKey(for: .now, pool: pool)
        return splits.filter {
            $0.kind == .budgetPool
                && $0.targetID == pool.id
                && CalendarService.splitCounts(in: key, splitKey: $0.periodKey, pool: pool)
        }
    }

    private var assignedEntries: [LedgerEntry] {
        let ids = Set(periodSplits.map(\.transactionID))
        return entries.filter { ids.contains($0.id) }
    }

    /// Returns a booking's amount in the pool.
    private func assignedAmount(_ entry: LedgerEntry) -> Int {
        periodSplits.filter { $0.transactionID == entry.id }.reduce(0) { $0 + $1.amountCents }
    }
}

/// Creates or edits a pool.
private struct BudgetPoolForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    private let existing: BudgetPool?
    @State private var name: String
    @State private var amount: String
    @State private var mode: BudgetPeriodMode
    @State private var scalable: Bool
    @State private var rules: [String]
    @State private var newRule = ""
    @State private var showingPayeePicker = false

    init(pool: BudgetPool?) {
        existing = pool
        _name = State(initialValue: pool?.name ?? "")
        _amount = State(initialValue: pool.map { String(format: "%.2f", Double($0.amountCents) / 100) } ?? "")
        _mode = State(initialValue: pool?.periodMode ?? .salaryPeriod)
        _scalable = State(initialValue: pool?.isScalable ?? false)
        _rules = State(initialValue: pool.map { BudgetPayeeRules.rules(for: $0.id, owner: .budgetPool) } ?? [])
    }

    var body: some View {
        NavigationStack {
            AppForm {
                TextField(Strings.General.name, text: $name)
                TextField(Strings.General.budget, text: $amount).keyboardType(.decimalPad)
                    .infoAccessory(Strings.Finance.aPoolIsABudgetFor)
                Picker(Strings.General.period, selection: $mode) {
                    ForEach(BudgetPeriodMode.allCases) { Text($0.label).tag($0) }
                }
                Toggle(Strings.Finance.scalable, isOn: $scalable)
                PayeeRulesSection(rules: $rules, newRule: $newRule, showingPicker: $showingPayeePicker, isExclusive: false)
            }
            .payeeRulePicker(isPresented: $showingPayeePicker, rules: $rules)
            .appGlassList()
            .navigationTitle(existing == nil ? Strings.Finance.newPool : Strings.Finance.editPool)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Strings.General.cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.General.save2) { save() }
                }
            }
        }
    }

    /// Saves the pool.
    private func save() {
        guard let cents = Money.cents(from: amount), !name.isEmpty else { return }
        let pool: BudgetPool
        if let existing {
            existing.name = name
            existing.amountCents = abs(cents)
            existing.accountID = nil
            existing.periodMode = mode
            existing.isScalable = scalable
            pool = existing
        } else {
            pool = BudgetPool(
                name: name,
                amountCents: abs(cents),
                accountID: nil,
                periodMode: mode,
                salaryStartDay: 1,
                isScalable: scalable
            )
            context.insert(pool)
        }
        // A rule still typed in the field counts too, and rules cover the past as well.
        BudgetPayeeRules.set(rules + [newRule], for: pool.id, owner: .budgetPool)
        let entries = (try? context.fetch(FetchDescriptor<LedgerEntry>())) ?? []
        PoolPayeeRules.applyToExisting(pool, entries: entries, context: context)
        try? context.save()
        dismiss()
    }
}

/// Assigns bookings to a pool.
private struct PoolBookingPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var splits: [TransactionSplit]
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]
    let pool: BudgetPool
    @State private var selected: Set<UUID> = []
    @State private var query = ""

    var body: some View {
        NavigationStack {
            Group {
                if availableEntries.isEmpty {
                    ContentUnavailableView(
                        Strings.Finance.noFreeTransactions,
                        systemImage: "tray",
                        description: Text(Strings.Finance.transactionsThatAreNotYetAssigned)
                    )
                } else {
                    bookingList
                }
            }
            .searchable(text: $query, prompt: Strings.Finance.searchTransactions)
            .appGlassList()
            .navigationTitle(Strings.Finance.assignTransaction)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.General.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.General.save2) { save() }
                        .disabled(selected.isEmpty)
                }
            }
        }
    }

    private var bookingList: some View {
        List(filtered) { entry in
                Button {
                    if selected.contains(entry.id) {
                        selected.remove(entry.id)
                    } else {
                        selected.insert(entry.id)
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: selected.contains(entry.id) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(selected.contains(entry.id) ? Color.accentColor : Color.secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.title)
                                .foregroundStyle(.primary)
                            Text(AppDate.numeric(entry.date))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(Money.string(cents: abs(entry.amountCents)))
                            .foregroundStyle(.primary)
                    }
                }
                .buttonStyle(.plain)
                .appGlassRow()
            }
    }

    private var availableEntries: [LedgerEntry] {
        let assigned = Set(
            splits
                .filter { $0.kind == .budgetPool && $0.targetID == pool.id }
                .map(\.transactionID)
        )
        return entries.filter { !assigned.contains($0.id) && $0.amountCents != 0 }
    }

    private var filtered: [LedgerEntry] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return availableEntries }
        return availableEntries.filter {
            $0.title.localizedCaseInsensitiveContains(text) || $0.notes.localizedCaseInsensitiveContains(text)
        }
    }

    /// Saves the assignments.
    private func save() {
        for entry in entries where selected.contains(entry.id) {
            let absolute = abs(entry.amountCents)
            guard absolute > 0 else { continue }
            context.insert(TransactionSplit(
                transactionID: entry.id,
                targetID: pool.id,
                kind: .budgetPool,
                periodKey: CalendarService.periodKey(for: entry.date, pool: pool),
                amountCents: absolute
            ))
        }
        try? context.save()
        dismiss()
    }
}
