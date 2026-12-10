import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// Money owed to or by contacts.
struct DebtsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \DebtEntry.date, order: .reverse) private var debts: [DebtEntry]
    @Query private var entries: [LedgerEntry]
    @State private var showingNew = false
    @State private var repaying: DebtEntry?

    var body: some View {
        List {
            Section {
                LabeledContent(L("Bekomme ich", "Owed to me"), value: Money.string(cents: total(.owedToMe)))
                LabeledContent(L("Schulde ich", "I owe"), value: Money.string(cents: total(.iOwe)))
            }
            .appGlassRow()
            ForEach(debts) { debt in
                HStack {
                    Button {
                        debt.isSettled.toggle()
                        try? context.save()
                    } label: {
                        Image(systemName: debt.isSettled ? "checkmark.circle.fill" : "circle")
                    }
                    VStack(alignment: .leading) {
                        Text(debt.contactName)
                        Text(debt.title).font(.caption).foregroundStyle(.secondary)
                        if let caption = splitCaption(debt) {
                            Text(caption).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Text(Money.string(cents: debt.amountCents))
                }
                .appGlassRow()
                .swipeActions(edge: .leading) {
                    if openCents(debt) > 0 {
                        Button(L("Rückzahlung", "Repayment"), systemImage: "arrow.uturn.backward.circle") { repaying = debt }
                            .tint(.green)
                    }
                }
            }
            .onDelete { offsets in
                offsets.map { debts[$0] }.forEach { debt in
                    ExpenseSplit.removeShare(ofDebt: debt.id)
                    context.delete(debt)
                }
                try? context.save()
            }
        }
        .appGlassList()
        .navigationTitle(L("Schulden", "Debts"))
        .toolbar { Button { showingNew = true } label: { Image(systemName: "plus") } }
        .sheet(isPresented: $showingNew) { DebtForm() }
        .sheet(item: $repaying) { DebtRepaymentView(debt: $0, openCents: openCents($0)) }
    }

    /// What repayment bookings do not cover yet of a debt from a split; 0 for any other debt.
    private func openCents(_ debt: DebtEntry) -> Int {
        guard let share = ExpenseSplit.share(ofDebt: debt.id) else { return 0 }
        return max(0, share.cents - ExpenseSplit.repaidCents(ofDebt: debt.id, entries: entries))
    }

    /// Says that a debt came from a split, and what is still open.
    private func splitCaption(_ debt: DebtEntry) -> String? {
        guard ExpenseSplit.share(ofDebt: debt.id) != nil else { return nil }
        let open = openCents(debt)
        return open > 0
            ? L("Geteilte Ausgabe, offen: \(Money.string(cents: open))", "Split expense, open: \(Money.string(cents: open))")
            : L("Geteilte Ausgabe, zurückgezahlt", "Split expense, repaid")
    }

    /// Sums the debts of a direction.
    private func total(_ direction: DebtDirection) -> Int {
        debts.filter { !$0.isSettled && $0.direction == direction }.reduce(0) { $0 + $1.amountCents }
    }
}

/// Creates or edits a debt.
private struct DebtForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var contact = ""
    @State private var title = ""
    @State private var amount = ""
    @State private var direction = DebtDirection.owedToMe
    @State private var date = Date.now

    var body: some View {
        NavigationStack {
            AppForm {
                TextField(L("Kontakt", "Contact"), text: $contact)
                TextField(L("Beschreibung", "Description"), text: $title)
                TextField(L("Betrag", "Amount"), text: $amount).keyboardType(.decimalPad)
                Picker(L("Richtung", "Direction"), selection: $direction) {
                    ForEach(DebtDirection.allCases) { Text($0.label).tag($0) }
                }
                AppDateField(title: L("Datum", "Date"), selection: $date)
            }
            .appGlassList()
            .navigationTitle(L("Neue Schuld", "New debt"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("Abbrechen", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Speichern", "Save")) {
                        guard let cents = Money.cents(from: amount), !contact.isEmpty else { return }
                        context.insert(DebtEntry(contactName: contact, title: title, amountCents: abs(cents), direction: direction, date: date))
                        try? context.save()
                        dismiss()
                    }
                }
            }
        }
    }
}
