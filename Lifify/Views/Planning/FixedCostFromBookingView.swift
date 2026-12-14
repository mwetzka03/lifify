import LififyCore
import LififyFinance
import SwiftData
import SwiftUI

/// Creates a fixed cost from a booking: the person picks which payments of the same payee belong to it.
///
/// Amounts may differ between the payments. The payee is remembered, so later imports assign its new
/// bookings on their own (`FixedCostFromBooking`).
struct FixedCostFromBookingView: View {
    let source: LedgerEntry
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var entries: [LedgerEntry]
    @State private var draft: FixedCostDraft
    @State private var chosen: Set<UUID>
    @State private var related: [LedgerEntry] = []

    /// Starts with the values of the booking itself until the related payments are loaded.
    init(source: LedgerEntry) {
        self.source = source
        _draft = State(initialValue: FixedCostFromBooking.suggestedDraft(name: source.title, source: source, chosen: [source]))
        _chosen = State(initialValue: [source.id])
    }

    var body: some View {
        NavigationStack {
            AppForm {
                Section {
                    FixedCostFields(draft: $draft)
                }
                Section {
                    ForEach(related) { entry in
                        bookingToggle(entry)
                    }
                } header: {
                    InfoHeader(Strings.Finance.relatedBookings, info: Strings.Finance.samePayeeOrIbanAlsoWith)
                }
            }
            .navigationTitle(Strings.Finance.addAsFixedCost)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.General.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.Finance.create, action: create)
                        .disabled(!draft.isComplete)
                }
            }
            .task {
                related = FixedCostFromBooking.related(to: source, in: entries)
                chosen = Set(related.map(\.id))
                // The other payments refine rhythm and first date; name and icon stay as the person sees them.
                let suggested = FixedCostFromBooking.suggestedDraft(name: draft.name, source: source, chosen: related)
                draft.cadence = suggested.cadence
                draft.firstDate = suggested.firstDate
                draft.amountText = suggested.amountText
                draft.day = suggested.day
            }
        }
    }

    /// One payment with a check mark that says whether it belongs to the fixed cost.
    private func bookingToggle(_ entry: LedgerEntry) -> some View {
        Button {
            if chosen.contains(entry.id) { chosen.remove(entry.id) } else { chosen.insert(entry.id) }
        } label: {
            HStack {
                Image(systemName: chosen.contains(entry.id) ? "checkmark.circle.fill" : "circle")
                    .appAccentForeground()
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.title).foregroundStyle(.primary).lineLimit(1)
                    Text(AppDate.numeric(entry.date)).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text(Money.string(cents: entry.amountCents))
                    .foregroundStyle(BookingClassification.differenceColor(entry.amountCents))
            }
        }
        .buttonStyle(.plain)
        .disabled(entry.id == source.id)
    }

    /// Creates the fixed cost from the chosen bookings and closes the sheet.
    private func create() {
        guard let cost = draft.save(into: nil, context: context) else { return }
        let picked = related.filter { chosen.contains($0.id) }
        FixedCostFromBooking.link(cost: cost, source: source, chosen: picked, context: context)
        dismiss()
    }
}

/// Links an income to an earlier expense as its refund.
///
/// Expenses of the same payee or IBAN stand in their own box above all others, so the order explains itself.
struct RefundLinkPicker: View {
    let income: LedgerEntry
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]

    var body: some View {
        let groups = RefundCandidates.groups(for: income, in: entries)
        NavigationStack {
            AppForm {
                Section {
                    if groups.suggested.isEmpty {
                        Text(Strings.Finance.noExpenseWithTheSameName)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(groups.suggested) { expenseButton($0) }
                } header: {
                    InfoHeader(Strings.Finance.suggestions, info: Strings.Finance.sameNameOrIbanAsThe)
                }
                Section {
                    ForEach(groups.others) { expenseButton($0) }
                } header: {
                    InfoHeader(Strings.Finance.allExpenses, info: Strings.Finance.theIncomeThenCountsAsA)
                }
            }
            .navigationTitle(Strings.Finance.chooseExpense)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.General.cancel) { dismiss() }
                }
            }
        }
    }

    /// One expense that links the income to it when tapped.
    private func expenseButton(_ expense: LedgerEntry) -> some View {
        Button {
            RefundLinkStore.link(refundID: income.id, to: expense.id)
            dismiss()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(expense.title).foregroundStyle(.primary).lineLimit(1)
                    Text(AppDate.numeric(expense.date)).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text(Money.string(cents: expense.amountCents))
                    .foregroundStyle(BookingClassification.differenceColor(expense.amountCents))
            }
        }
        .buttonStyle(.plain)
    }
}
