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
                    LabeledContent(Strings.Finance.amount, value: Money.string(cents: abs(entry.amountCents)))
                    Toggle(Strings.Finance.iPayAShareToo, isOn: $payerShares)
                    Button(Strings.Finance.splitEqually, systemImage: "equal.circle", action: splitEqually)
                }
                .appGlassRow()
                Section {
                    ForEach($people, id: \.id) { $person in
                        HStack {
                            TextField(Strings.General.name, text: $person.name)
                            TextField(Strings.Finance.share, text: $person.amount)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(maxWidth: 110)
                        }
                    }
                    .onDelete { people.remove(atOffsets: $0) }
                    Button(Strings.Finance.addPerson, systemImage: "person.badge.plus") {
                        people.append((UUID(), "", ""))
                    }
                } header: {
                    InfoHeader(Strings.Finance.whoOwesYouWhat, info: Strings.Finance.eachShareBecomesADebtOwed)
                }
                .appGlassRow()
            }
            .navigationTitle(Strings.Finance.splitExpense)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Strings.General.cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(Strings.Finance.split, action: save) }
            }
            .alert(Strings.Finance.thatDoesnTFit, isPresented: $failed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(Strings.Finance.eachPersonNeedsANameAnd)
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
                    LabeledContent(Strings.General.openText, value: Money.string(cents: openCents))
                    TextField(Strings.Finance.amount, text: $amount).keyboardType(.decimalPad)
                    AppDateField(title: Strings.Finance.date, selection: $date)
                } header: {
                    InfoHeader(Strings.Finance.repayment, info: Strings.Finance.theRepaymentIsBookedAsA)
                }
                .appGlassRow()
            }
            .navigationTitle(Strings.Finance.bookRepayment)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Strings.General.cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.Finance.book) {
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
