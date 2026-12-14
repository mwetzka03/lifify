import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// Creates or edits a booking.
struct TransactionFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.name) private var accounts: [Account]
    @Query(sort: \FixedCost.name) private var fixedCosts: [FixedCost]
    @Query(sort: \VariableBudget.name) private var variableBudgets: [VariableBudget]
    @Query(sort: \BudgetPool.name) private var pools: [BudgetPool]
    @Query(sort: \ShoppingItem.name) private var shopping: [ShoppingItem]
    @Query private var allSplits: [TransactionSplit]
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]
    @State private var transferForecasts: [TransferForecastRecord] = []
    @StateObject private var viewModel: TransactionFormViewModel

    init(entry: LedgerEntry?, splits: [TransactionSplit], refundOriginal: LedgerEntry? = nil, lockedCategory: BookingCategory? = nil) {
        _viewModel = StateObject(wrappedValue: TransactionFormViewModel(
            entry: entry,
            splits: splits,
            refundOriginal: refundOriginal,
            lockedCategory: lockedCategory
        ))
    }

    var body: some View {
        NavigationStack {
            AppForm {
                basicsSection
                accountsSection
                refundSection
                transferSection
                assignmentSections
                errorSection
            }
            .appGlassList()
            .navigationTitle(viewModel.formTitle)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                viewModel.refineIfNeeded(accounts: accounts)
                viewModel.prepareAccounts(accounts)
                transferForecasts = TransferForecastStore.all().filter(\.active)
            }
            .onChange(of: accounts.count) { _, _ in
                viewModel.refineIfNeeded(accounts: accounts)
                viewModel.prepareAccounts(accounts)
            }
            .onChange(of: viewModel.category) { _, category in
                viewModel.fillAccounts(for: category, accounts: accounts)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.General.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.General.save2) {
                        if viewModel.save(context: context, pools: pools, allSplits: allSplits, accounts: accounts, entries: entries) { dismiss() }
                    }
                }
            }
        }
    }

    /// Category, title, amount, date, and note.
    @ViewBuilder
    private var basicsSection: some View {
        Section {
            if viewModel.allowsCategoryChange {
                Picker(Strings.General.category, selection: $viewModel.category) {
                    ForEach(BookingCategory.manualChoices) { category in
                        Text(category.label).tag(category)
                    }
                }
            } else {
                LabeledContent(Strings.General.category, value: viewModel.category.label)
            }
            TextField(Strings.General.title, text: $viewModel.title)
            TextField(Strings.Finance.amount, text: $viewModel.amountText)
                .keyboardType(.decimalPad)
            AppDateField(title: Strings.Finance.date, selection: $viewModel.date)
            TextField(Strings.Finance.note, text: $viewModel.notes, axis: .vertical)
        }
        .appGlassRow()
    }

    /// One account, or for a transfer the two accounts.
    @ViewBuilder
    private var accountsSection: some View {
        Section(Strings.General.accounts) {
            if viewModel.category.usesTwoAccounts {
                accountPicker(Strings.General.from, selection: $viewModel.fromAccountID, portfolio: viewModel.category == .portfolioSale)
                accountPicker(Strings.Finance.to, selection: $viewModel.toAccountID, portfolio: viewModel.category == .portfolioBuy || viewModel.category == .savingsPlan)
            } else {
                accountPicker(
                    Strings.General.account,
                    selection: $viewModel.accountID,
                    portfolio: false,
                    alsoPortfolio: viewModel.category == .cashback || viewModel.category == .portfolioGift
                )
            }
        }
        .appGlassRow()
    }

    /// For a refund: the expense it pays back.
    @ViewBuilder
    private var refundSection: some View {
        if viewModel.category == .refund {
            Section(Strings.Finance.originalTransaction) {
                if expenseChoices.isEmpty {
                    Text(Strings.Finance.thereIsNoExpenseToRefund)
                        .foregroundStyle(.secondary)
                } else {
                    Picker(Strings.General.expense, selection: $viewModel.refundOriginalID) {
                        Text(Strings.General.select).tag(Optional<UUID>.none)
                        ForEach(expenseChoices) { entry in
                            Text(expenseChoiceLabel(entry))
                                .tag(Optional(entry.id))
                        }
                    }
                }
            }
            .appGlassRow()
        }
    }

    /// For a transfer: the planned transfer it books.
    @ViewBuilder
    private var transferSection: some View {
        if viewModel.category == .transfer {
            Section(Strings.Finance.forecast) {
                Picker(Strings.Finance.transferForecast, selection: $viewModel.transferForecastID) {
                    Text(Strings.General.none).tag(Optional<UUID>.none)
                    ForEach(transferForecasts) { forecast in
                        Text(forecast.name).tag(Optional(forecast.id))
                    }
                }
            }
            .appGlassRow()
        }
    }

    /// For an expense: fixed cost, shopping, variable costs, and budget pools.
    @ViewBuilder
    private var assignmentSections: some View {
        if viewModel.category == .expense {
            Section(Strings.Finance.directAssignment) {
                optionalPicker(Strings.Finance.fixedCost, selection: $viewModel.fixedCostID, values: fixedCosts.map { ($0.id, $0.name) })
                optionalPicker(Strings.Finance.shopping, selection: $viewModel.shoppingItemID, values: shopping.map { ($0.id, $0.name) })
            }
            .appGlassRow()
            // A variable cost always shows as a split: one with the full amount, or several shares.
            SplitSection(
                title: Strings.Finance.variableCosts,
                drafts: $viewModel.variableSplits,
                values: variableBudgets.map { ($0.id, $0.name) }
            )
            SplitSection(
                title: Strings.Finance.splitBudgetPools,
                drafts: $viewModel.poolSplits,
                values: pools.map { ($0.id, $0.name) }
            )
        }
    }

    /// The message of a failed save.
    @ViewBuilder
    private var errorSection: some View {
        if let error = viewModel.errorMessage {
            Section { Text(error).foregroundStyle(.red) }
            .appGlassRow()
        }
    }

    /// The expenses a refund can pay back.
    private var expenseChoices: [LedgerEntry] {
        entries.filter { $0.kind == .expense && $0.id != viewModel.id }
    }

    /// Labels an expense choice.
    private func expenseChoiceLabel(_ entry: LedgerEntry) -> String {
        "\(entry.title) · \(AppDate.numeric(entry.date)) · \(Money.string(cents: abs(entry.amountCents)))"
    }

    /// An account picker.
    private func accountPicker(
        _ title: String,
        selection: Binding<UUID?>,
        portfolio: Bool,
        alsoPortfolio: Bool = false
    ) -> some View {
        let choices = accounts.filter { account in
            guard account.kind != .savingsGroup else { return false }
            if alsoPortfolio { return account.kind == .portfolio || account.kind == .checking }
            return portfolio ? account.kind == .portfolio : account.kind != .portfolio
        }
        return Picker(title, selection: selection) {
            Text(Strings.General.select).tag(Optional<UUID>.none)
            ForEach(choices) { account in
                Text(account.kind == .checking ? account.name : "\(account.name) · \(account.kind.label)")
                    .tag(Optional(account.id))
            }
        }
    }

    /// A picker with an empty choice.
    private func optionalPicker(_ title: String, selection: Binding<UUID?>, values: [(UUID, String)]) -> some View {
        Picker(title, selection: selection) {
            Text(Strings.General.none).tag(Optional<UUID>.none)
            ForEach(values, id: \.0) { value in
                Text(value.1).tag(Optional(value.0))
            }
        }
    }
}

/// Splits a booking across budgets and pools.
private struct SplitSection: View {
    let title: String
    @Binding var drafts: [SplitDraft]
    let values: [(UUID, String)]

    var body: some View {
        Section(title) {
            ForEach($drafts) { $draft in
                HStack {
                    Picker(Strings.General.target, selection: $draft.targetID) {
                        Text(Strings.General.select).tag(Optional<UUID>.none)
                        ForEach(values, id: \.0) { value in
                            Text(value.1).tag(Optional(value.0))
                        }
                    }
                    .labelsHidden()
                    TextField(Strings.Finance.amount, text: $draft.amountText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
            }
            .onDelete { drafts.remove(atOffsets: $0) }
            Button {
                drafts.append(SplitDraft())
            } label: {
                Label(Strings.Finance.addSplit, systemImage: "plus")
            }
        }
        .appGlassRow()
    }
}
