import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// The expense groups.
struct ExpenseGroupsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \ExpenseGroup.date, order: .reverse) private var groups: [ExpenseGroup]
    @Query private var lines: [ExpenseGroupLine]
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]
    @AppStorage(ExpenseGroupAssignmentStore.revisionKey) private var assignmentRevision = 0
    @State private var showingNew = false
    @State private var edited: ExpenseGroup?

    var body: some View {
        let _ = assignmentRevision
        List {
            ForEach(groups) { group in
                NavigationLink {
                    ExpenseGroupDetailView(group: group)
                } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(group.name)
                            Text(AppDate.numeric(group.date))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(Money.string(cents: total(for: group)))
                    }
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) { delete(group) } label: {
                        Label(Strings.General.delete, systemImage: "trash")
                    }
                }
                .swipeActions(edge: .leading, allowsFullSwipe: false) {
                    Button { edited = group } label: {
                        Label(Strings.General.edit, systemImage: "pencil")
                    }
                    .appAccentTint()
                }
                .appGlassRow()
            }
        }
        .overlay {
            if groups.isEmpty { ContentUnavailableView(Strings.Finance.noExpenseGroups, systemImage: "square.stack.3d.up") }
        }
        .appGlassList()
        .navigationTitle(Strings.Finance.expenseGroups)
        .toolbar { Button { showingNew = true } label: { Image(systemName: "plus") } }
        .sheet(isPresented: $showingNew) { ExpenseGroupForm(group: nil) }
        .sheet(item: $edited) { ExpenseGroupForm(group: $0) }
    }

    /// Sums a group.
    private func total(for group: ExpenseGroup) -> Int {
        let ids = Set(ExpenseGroupAssignmentStore.entryIDs(in: group.id))
        return entries.filter { ids.contains($0.id) }.reduce(0) { $0 + abs($1.amountCents) }
    }

    /// Deletes a group with its lines.
    private func delete(_ group: ExpenseGroup) {
        lines.filter { $0.groupID == group.id }.forEach(context.delete)
        ExpenseGroupAssignmentStore.removeGroup(group.id)
        context.delete(group)
        try? context.save()
    }
}

/// Details of a group.
private struct ExpenseGroupDetailView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]
    @AppStorage(ExpenseGroupAssignmentStore.revisionKey) private var assignmentRevision = 0
    let group: ExpenseGroup
    @State private var showingAssign = false

    private var assigned: [LedgerEntry] {
        _ = assignmentRevision
        let ids = Set(ExpenseGroupAssignmentStore.entryIDs(in: group.id))
        return entries.filter { ids.contains($0.id) }
    }

    var body: some View {
        List {
            if !group.notes.isEmpty {
                Section { Text(group.notes) }
                    .appGlassRow()
            }
            Section {
                if assigned.isEmpty {
                    Text(Strings.Finance.noTransactionAssignedYet)
                        .foregroundStyle(.secondary)
                }
                ForEach(assigned) { entry in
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
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button {
                            ExpenseGroupAssignmentStore.clear(entryID: entry.id)
                        } label: {
                            Label(Strings.Finance.remove, systemImage: "minus.circle")
                        }
                        .tint(.orange)
                    }
                }
            } header: {
                InfoHeader("\(Strings.Finance.total): \(Money.string(cents: assigned.reduce(0) { $0 + abs($1.amountCents) }))", info: Strings.Finance.theGroupAppliesOnlyHereThe)
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(group.name)
        .toolbar { Button { showingAssign = true } label: { Image(systemName: "plus") } }
        .sheet(isPresented: $showingAssign) { ExpenseBookingPicker(groupID: group.id) }
    }
}

/// Creates or edits a group.
private struct ExpenseGroupForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    private let existing: ExpenseGroup?
    @State private var name: String
    @State private var date: Date
    @State private var notes: String

    init(group: ExpenseGroup?) {
        existing = group
        _name = State(initialValue: group?.name ?? "")
        _date = State(initialValue: group?.date ?? .now)
        _notes = State(initialValue: group?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            AppForm {
                TextField(Strings.General.name, text: $name)
                AppDateField(title: Strings.Finance.date, selection: $date)
                TextField(Strings.Finance.note, text: $notes, axis: .vertical)
            }
            .appGlassList()
            .navigationTitle(existing == nil ? Strings.General.newGroup : Strings.General.editGroup)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Strings.General.cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.General.save2) {
                        guard !name.isEmpty else { return }
                        if let existing {
                            existing.name = name
                            existing.date = date
                            existing.notes = notes
                        } else {
                            context.insert(ExpenseGroup(name: name, date: date, notes: notes))
                        }
                        try? context.save()
                        dismiss()
                    }
                }
            }
        }
    }
}

/// Assigns bookings to a group.
private struct ExpenseBookingPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]
    let groupID: UUID
    @State private var selected: Set<UUID> = []
    @State private var query = ""

    var body: some View {
        NavigationStack {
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
            .searchable(text: $query, prompt: Strings.Finance.searchTransactions)
            .appGlassList()
            .navigationTitle(Strings.Finance.assignTransactions)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                selected = Set(ExpenseGroupAssignmentStore.entryIDs(in: groupID))
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Strings.General.cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.General.save2) {
                        ExpenseGroupAssignmentStore.replace(groupID: groupID, entryIDs: selected)
                        dismiss()
                    }
                }
            }
        }
    }

    private var filtered: [LedgerEntry] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return entries }
        return entries.filter {
            $0.title.localizedCaseInsensitiveContains(text) || $0.notes.localizedCaseInsensitiveContains(text)
        }
    }
}
