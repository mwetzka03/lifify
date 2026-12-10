import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// Details of a booking.
struct TransactionDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var accounts: [Account]
    @Query private var holdings: [PortfolioHolding]
    @Query private var entries: [LedgerEntry]
    let entry: LedgerEntry
    var embedsNavigation = true
    @Query private var splits: [TransactionSplit]
    @Query(sort: \FixedCost.name) private var fixedCosts: [FixedCost]
    @Query(sort: \VariableBudget.name) private var variableBudgets: [VariableBudget]
    @Query(sort: \BudgetPool.name) private var pools: [BudgetPool]
    @Query(sort: \ShoppingItem.name) private var shopping: [ShoppingItem]
    @Query(sort: \ExpenseGroup.date, order: .reverse) private var expenseGroups: [ExpenseGroup]
    @Query(sort: \IncomeForecast.name) private var incomeForecasts: [IncomeForecast]
    @AppStorage(ExpenseGroupAssignmentStore.revisionKey) private var expenseGroupRevision = 0
    @State private var showingRefund = false
    @State private var showingFixedCost = false
    @State private var showingRefundLink = false
    @State private var showingSplit = false

    var body: some View {
        Group {
            if embedsNavigation {
                NavigationStack { formContent }
            } else {
                formContent
            }
        }
    }

    /// The sections of the booking and its sheets.
    private var formContent: some View {
        AppForm {
            summarySection
            actionSections
            refundSections
            saleSection
            transferSection
            assignmentSection
            accountsSection
            detailsSection
        }
        .appGlassList()
        .navigationTitle(entry.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(L("Fertig", "Done")) { dismiss() }
            }
        }
        .sheet(isPresented: $showingRefund) {
            TransactionFormView(entry: nil, splits: splits, refundOriginal: entry)
        }
        .sheet(isPresented: $showingFixedCost) {
            FixedCostFromBookingView(source: entry)
        }
        .sheet(isPresented: $showingRefundLink) {
            RefundLinkPicker(income: entry)
        }
        .sheet(isPresented: $showingSplit) {
            ExpenseSplitView(entry: entry)
        }
    }

    /// The category, amount, what it counts as, and the date.
    @ViewBuilder
    private var summarySection: some View {
        Section {
            LabeledContent(L("Kategorie", "Category"), value: category.label)
            HStack {
                Text(L("Betrag", "Amount"))
                Spacer()
                Text(Money.string(cents: displayAmount))
                    .foregroundStyle(BookingClassification.amountColor(category: category, signed: displayAmount))
            }
            if let remainder = expenseRemainder {
                HStack {
                    Text(L("Zählt als", "Counts as"))
                    Spacer()
                    Text(Money.string(cents: remainder))
                        .foregroundStyle(BookingClassification.differenceColor(remainder))
                }
            }
            LabeledContent(
                L("Datum", "Date"),
                value: AppDate.weekdayAndNumeric(entry.date)
            )
        }
        .appGlassRow()
    }

    /// Actions that start from an expense or an income: refund, fixed cost, or refund link.
    @ViewBuilder
    private var actionSections: some View {
        if category == .expense {
            Section {
                Button {
                    showingRefund = true
                } label: {
                    Label(L("Rückerstattung anlegen", "Add refund"), systemImage: "arrow.uturn.backward.circle")
                }
                Button {
                    showingSplit = true
                } label: {
                    Label(L("Ausgabe teilen", "Split expense"), systemImage: "person.2")
                }
                if entry.fixedCostID == nil {
                    Button {
                        showingFixedCost = true
                    } label: {
                        Label(L("Als Fixkosten anlegen", "Add as fixed cost"), systemImage: "repeat")
                    }
                }
            }
            .appGlassRow()
        }
        if category == .income {
            Section {
                Button {
                    showingRefundLink = true
                } label: {
                    Label(L("Als Rückerstattung verknüpfen", "Link as refund"), systemImage: "arrow.uturn.backward.circle")
                }
            }
            .appGlassRow()
        }
    }

    /// For a refund its original booking; for a booking its refunds.
    @ViewBuilder
    private var refundSections: some View {
        if category == .refund {
            Section(L("Ursprüngliche Buchung", "Original transaction")) {
                if let original = originalBooking {
                    NavigationLink {
                        TransactionDetailView(entry: original, embedsNavigation: false)
                    } label: {
                        linkedBookingLine(original)
                    }
                } else {
                    Text(L("Die ursprüngliche Buchung fehlt.", "The original transaction is missing."))
                        .foregroundStyle(.secondary)
                }
                if entry.kind == .income {
                    Button(L("Verknüpfung lösen", "Remove link"), role: .destructive) {
                        RefundLinkStore.unlink(refundID: entry.id)
                        // The category depends on the link, so the screen closes instead of showing stale data.
                        dismiss()
                    }
                }
            }
            .appGlassRow()
        }
        if !linkedRefunds.isEmpty {
            Section(L("Rückerstattungen", "Refunds")) {
                ForEach(linkedRefunds) { refund in
                    NavigationLink {
                        TransactionDetailView(entry: refund, embedsNavigation: false)
                    } label: {
                        linkedBookingLine(refund)
                    }
                }
            }
            .appGlassRow()
        }
    }

    /// For a depot sale: purchase price, sale price, and the difference.
    @ViewBuilder
    private var saleSection: some View {
        if category == .portfolioSale {
            Section(L("Verkauf", "Sale")) {
                LabeledContent(L("Einkaufspreis", "Purchase price"), value: saleCostText)
                LabeledContent(L("Verkaufspreis", "Sale price"), value: saleProceedsText)
                HStack {
                    Text(L("Differenz", "Difference"))
                    Spacer()
                    Text(saleDifferenceText)
                        .foregroundStyle(saleDifferenceColor)
                }
            }
            .appGlassRow()
        }
    }

    /// For a transfer: both sides with their signs.
    @ViewBuilder
    private var transferSection: some View {
        if let from = account(entry.fromAccountID), let to = account(entry.toAccountID) {
            Section(L("Beide Buchungen", "Both transactions")) {
                accountLine(from, signed: -abs(entry.amountCents))
                accountLine(to, signed: abs(entry.amountCents))
            }
            .appGlassRow()
        }
    }

    /// Where the booking is assigned: pools, groups, budgets, and more.
    @ViewBuilder
    private var assignmentSection: some View {
        if !assignmentRows.isEmpty {
            Section(L("Zuordnung", "Assignment")) {
                ForEach(assignmentRows) { row in
                    LabeledContent(row.title, value: row.value)
                }
            }
            .appGlassRow()
        }
    }

    /// The accounts the booking touches.
    @ViewBuilder
    private var accountsSection: some View {
        Section(L("Konten", "Accounts")) {
            if let account = account(entry.accountID) {
                LabeledContent(L("Konto", "Account"), value: account.name)
                if !account.iban.isEmpty {
                    LabeledContent("IBAN", value: account.iban)
                }
            }
            if let account = account(entry.fromAccountID) {
                LabeledContent(L("Von", "From"), value: account.name)
            }
            if let account = account(entry.toAccountID) {
                LabeledContent(L("Nach", "To"), value: account.name)
            }
        }
        .appGlassRow()
    }

    /// The imported details and IBANs.
    @ViewBuilder
    private var detailsSection: some View {
        if !entry.notes.isEmpty {
            Section(L("Buchungsdetails", "Transaction details")) {
                if !importDetails.isEmpty {
                    Text(importDetails)
                        .textSelection(.enabled)
                }
                if !importIBANs.sender.isEmpty {
                    LabeledContent(
                        L("Sender-IBAN", "Sender IBAN"),
                        value: importIBANs.sender
                    )
                }
                if !importIBANs.recipient.isEmpty {
                    LabeledContent(
                        L("Empfänger-IBAN", "Recipient IBAN"),
                        value: importIBANs.recipient
                    )
                }
            }
            .appGlassRow()
        }
    }

    /// The assignments of the booking as lines.
    private var assignmentRows: [AssignmentLine] {
        _ = expenseGroupRevision
        var rows: [AssignmentLine] = []
        for split in splits where split.transactionID == entry.id && split.kind == .budgetPool {
            guard let pool = pools.first(where: { $0.id == split.targetID }) else { continue }
            rows.append(AssignmentLine(
                id: "pool-\(split.id.uuidString)",
                title: L("Budgetpool", "Budget pool"),
                value: "\(pool.name) · \(Money.string(cents: split.amountCents))"
            ))
        }
        if let groupID = ExpenseGroupAssignmentStore.groupID(for: entry.id),
           let group = expenseGroups.first(where: { $0.id == groupID }) {
            rows.append(AssignmentLine(
                id: "group-\(group.id.uuidString)",
                title: L("Ausgabengruppe", "Expense group"),
                value: group.name
            ))
        }
        if let fixedID = entry.fixedCostID, let cost = fixedCosts.first(where: { $0.id == fixedID }) {
            rows.append(AssignmentLine(
                id: "fixed-\(cost.id.uuidString)",
                title: L("Fixkosten", "Fixed cost"),
                value: cost.name
            ))
        }
        let variableSplitTargets = Set(
            splits.filter { $0.transactionID == entry.id && $0.kind == .variableBudget }.map(\.targetID)
        )
        if let variableID = entry.variableBudgetID,
           !variableSplitTargets.contains(variableID),
           let budget = variableBudgets.first(where: { $0.id == variableID }) {
            rows.append(AssignmentLine(
                id: "variable-\(budget.id.uuidString)",
                title: L("Variable Kosten", "Variable cost"),
                value: budget.name
            ))
        }
        for split in splits where split.transactionID == entry.id && split.kind == .variableBudget {
            guard let budget = variableBudgets.first(where: { $0.id == split.targetID }) else { continue }
            rows.append(AssignmentLine(
                id: "variable-split-\(split.id.uuidString)",
                title: L("Variable Kosten", "Variable cost"),
                value: "\(budget.name) · \(Money.string(cents: split.amountCents))"
            ))
        }
        if let shoppingID = entry.shoppingItemID, let item = shopping.first(where: { $0.id == shoppingID }) {
            rows.append(AssignmentLine(
                id: "shopping-\(item.id.uuidString)",
                title: L("Einkauf", "Shopping"),
                value: item.name
            ))
        }
        if let forecastID = TransferForecastAssignmentStore.forecastID(for: entry.id),
           let forecast = TransferForecastStore.all().first(where: { $0.id == forecastID }) {
            rows.append(AssignmentLine(
                id: "transfer-\(forecast.id.uuidString)",
                title: L("Umbuchungsprognose", "Transfer forecast"),
                value: forecast.name
            ))
        }
        if let forecastID = IncomeAssignmentStore.forecastID(forEntryID: entry.id),
           let forecast = incomeForecasts.first(where: { $0.id == forecastID }) {
            rows.append(AssignmentLine(
                id: "income-\(forecast.id.uuidString)",
                title: L("Einnahmenprognose", "Income forecast"),
                value: forecast.name
            ))
        }
        return rows
    }

    private var expenseRemainder: Int? {
        guard category == .expense else { return nil }
        return RefundLinkStore.realExpenseCents(of: entry, entries: entries)
    }

    private var originalBooking: LedgerEntry? {
        guard let id = RefundLinkStore.originalID(for: entry.id) else { return nil }
        return entries.first { $0.id == id }
    }

    private var linkedRefunds: [LedgerEntry] {
        let ids = Set(RefundLinkStore.refundIDs(for: entry.id))
        return entries.filter { ids.contains($0.id) }.sorted { $0.date > $1.date }
    }

    /// A linked booking.
    private func linkedBookingLine(_ linked: LedgerEntry) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(linked.title)
                Text(AppDate.numeric(linked.date))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(Money.string(cents: abs(linked.amountCents)))
                .foregroundStyle(.primary)
        }
    }

    /// Finds an account.
    private func account(_ id: UUID?) -> Account? {
        accounts.first { $0.id == id }
    }

    /// One account with its signed amount.
    private func accountLine(_ account: Account, signed: Int) -> some View {
        HStack(spacing: 12) {
            Image(systemName: signed < 0 ? "arrow.up.circle" : "arrow.down.circle")
                .frame(width: 28)
                .foregroundStyle(.primary)
            Text(account.name)
            Spacer()
            Text(Money.string(cents: signed))
                .foregroundStyle(.primary)
                .monospacedDigit()
        }
    }

    private var category: BookingCategory {
        BookingClassification.category(of: entry, accounts: accounts, viewedAccountID: nil)
    }

    private var importIBANs: (sender: String, recipient: String) {
        BankImportService.ibans(from: entry.notes, amountCents: entry.amountCents)
    }

    private var importDetails: String {
        let normalizedNotes = entry.notes
            .replacingOccurrences(of: " ", with: "")
            .uppercased()
        if normalizedNotes == importIBANs.sender || normalizedNotes == importIBANs.recipient {
            return ""
        }
        return entry.notes.components(separatedBy: .newlines)
            .filter {
                let label = $0.split(separator: ":", maxSplits: 1).first?.lowercased() ?? ""
                return !label.contains("sender")
                    && !label.contains("empfänger")
                    && !label.contains("recipient")
            }
            .joined(separator: "\n")
    }

    private var displayAmount: Int {
        BookingClassification.signedAmount(of: entry, category: category, viewedAccountID: nil)
    }

    private var saleEconomics: SaleEconomics? {
        HoldingMaintenance.saleEconomics(for: entry, holdings: holdings)
    }

    private var saleCostText: String {
        saleEconomics.map { Money.string(cents: $0.costCents) } ?? "—"
    }

    private var saleProceedsText: String {
        if let saleEconomics { return Money.string(cents: saleEconomics.proceedsCents) }
        return Money.string(cents: abs(entry.amountCents))
    }

    private var saleDifferenceText: String {
        saleEconomics.map { Money.signed(cents: $0.differenceCents) } ?? "—"
    }

    private var saleDifferenceColor: Color {
        guard let difference = saleEconomics?.differenceCents else { return .secondary }
        return BookingClassification.differenceColor(difference)
    }
}


/// One assignment shown on a booking.
private struct AssignmentLine: Identifiable {
    var id: String
    var title: String
    var value: String
}
