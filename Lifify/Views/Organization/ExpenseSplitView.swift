import LififyCore
import LififyFinance
import SwiftData
import SwiftUI

/// Splits an expense among people; each share becomes a debt owed to the payer.
struct ExpenseSplitView: View {
    let entry: LedgerEntry
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    /// The people and their typed shares.
    @State private var people: [(id: UUID, name: String, amount: String)] = [(UUID(), "", "")]
    @State private var payerShares = true
    @State private var failed = false

    var body: some View {
        NavigationStack {
            AppForm {
                Section {
                    LabeledContent(L("Betrag", "Amount"), value: Money.string(cents: abs(entry.amountCents)))
                    Toggle(L("Ich trage einen Anteil", "I pay a share too"), isOn: $payerShares)
                    Button(L("Gleich aufteilen", "Split equally"), systemImage: "equal.circle", action: splitEqually)
                }
                .appGlassRow()
                Section {
                    ForEach($people, id: \.id) { $person in
                        HStack {
                            TextField(L("Name", "Name"), text: $person.name)
                            TextField(L("Anteil", "Share"), text: $person.amount)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(maxWidth: 110)
                        }
                    }
                    .onDelete { people.remove(atOffsets: $0) }
                    Button(L("Person hinzufügen", "Add person"), systemImage: "person.badge.plus") {
                        people.append((UUID(), "", ""))
                    }
                } header: {
                    InfoHeader(L("Wer schuldet dir was", "Who owes you what"), info: L(
                        "Jeder Anteil wird eine Schuld an dich. Im Budget zählt nur dein Teil. Eine Rückzahlung buchst du bei den Schulden.",
                        "Each share becomes a debt owed to you. Only your part counts in the budget. Book a repayment under Debts."
                    ))
                }
                .appGlassRow()
            }
            .navigationTitle(L("Ausgabe teilen", "Split expense"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("Abbrechen", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(L("Teilen", "Split"), action: save) }
            }
            .alert(L("Das passt nicht", "That doesn't fit"), isPresented: $failed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(L("Jede Person braucht einen Namen und einen Anteil über null, und zusammen dürfen die Anteile den Betrag nicht übersteigen.",
                       "Each person needs a name and a share above zero, and together the shares may not exceed the amount."))
            }
        }
    }

    /// Fills every share with an equal part of the amount.
    private func splitEqually() {
        let shares = ExpenseSplit.equalShares(totalCents: entry.amountCents, people: people.count, payerShares: payerShares)
        for index in people.indices { people[index].amount = Money.inputText(cents: shares[index]) }
    }

    /// Creates the debts, or explains why it did not work.
    private func save() {
        let shares = people.map { (name: $0.name, cents: Money.cents(from: $0.amount) ?? 0) }
        if ExpenseSplit.split(entry, among: shares, context: context).isEmpty {
            failed = true
        } else {
            dismiss()
        }
    }
}

/// Books a repayment of a split share as a new income linked to the expense.
struct DebtRepaymentView: View {
    let debt: DebtEntry
    let openCents: Int
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var entries: [LedgerEntry]
    @State private var amount = ""
    @State private var date = Date.now

    var body: some View {
        NavigationStack {
            AppForm {
                Section {
                    LabeledContent(debt.contactName, value: debt.title)
                    LabeledContent(L("Offen", "Open"), value: Money.string(cents: openCents))
                    TextField(L("Betrag", "Amount"), text: $amount).keyboardType(.decimalPad)
                    AppDateField(title: L("Datum", "Date"), selection: $date)
                } header: {
                    InfoHeader(L("Rückzahlung", "Repayment"), info: L("Die Rückzahlung wird als neue Einnahme gebucht und der geteilten Ausgabe als Rückerstattung zugeordnet.",
                           "The repayment is booked as a new income and linked to the split expense as a refund."))
                }
                .appGlassRow()
            }
            .navigationTitle(L("Rückzahlung buchen", "Book repayment"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("Abbrechen", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Buchen", "Book")) {
                        guard let cents = Money.cents(from: amount), cents > 0 else { return }
                        ExpenseSplit.bookRepayment(of: debt, cents: cents, date: date, entries: entries, context: context)
                        dismiss()
                    }
                }
            }
            .onAppear { amount = Money.inputText(cents: openCents) }
        }
    }
}
