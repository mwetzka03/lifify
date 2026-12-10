import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// All bookings of the selected scope; the list and its rules come from ``BookingList``.
struct TransactionsView: View {
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var filters: FinanceFilterStore
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]
    @Query private var holdings: [PortfolioHolding]
    @Query private var forecasts: [IncomeForecast]
    @Query private var splits: [TransactionSplit]
    @State private var search = ""
    @State private var newBookingCategory: BookingCategory?
    @State private var editing: LedgerEntry?
    @State private var selected: LedgerEntry?

    /// The bookings in the chosen scope.
    private var list: BookingList {
        BookingList(accounts: accounts, entries: entries, forecasts: forecasts, filters: filters)
    }

    var body: some View {
        let list = list
        VStack(spacing: 8) {
            FinanceFilterControls(periods: list.periods, accounts: list.filterAccounts)
                .padding(.horizontal, 12)
                .padding(.top, 8)
            transactionList(list)
        }
        .appGlassCanvas()
        .navigationTitle(L("Buchungen", "Transactions"))
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: L("Titel oder Notiz", "Title or note"))
        .toolbar {
            Menu {
                ForEach(BookingCategory.manualChoices) { category in
                    Button(category.label) { newBookingCategory = category }
                }
            } label: {
                Label(L("Buchung hinzufügen", "Add transaction"), systemImage: "plus")
            }
        }
        .sheet(item: $newBookingCategory) { category in
            TransactionFormView(entry: nil, splits: splits, lockedCategory: category)
        }
        .sheet(item: $editing) { entry in
            TransactionFormView(entry: entry, splits: splits)
        }
        .sheet(item: $selected) { entry in
            TransactionDetailView(entry: entry)
        }
    }

    /// The bookings of the scope, or a note when there are none.
    private func transactionList(_ list: BookingList) -> some View {
        let filtered = list.bookings(matching: search)
        return List {
            ForEach(filtered) { entry in
                row(entry, list: list)
            }
        }
        .scrollContentBackground(.hidden)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay {
            if filtered.isEmpty {
                ContentUnavailableView(
                    L("Keine Buchungen", "No transactions"),
                    systemImage: "list.bullet.rectangle",
                    description: Text(entries.isEmpty
                        ? L("Erfasse eine Einnahme, Ausgabe, Umbuchung oder Saldo-Korrektur.", "Add income, an expense, a transfer or a balance adjustment.")
                        : L("In diesem Zeitraum und Konto liegen keine Buchungen.", "There are no transactions in this period and account."))
                )
            }
        }
    }

    /// One booking: tapping shows it, swiping edits or deletes it.
    private func row(_ entry: LedgerEntry, list: BookingList) -> some View {
        Button {
            selected = entry
        } label: {
            TransactionRow(
                entry: entry,
                accounts: accounts,
                holdings: holdings,
                ledgerEntries: entries,
                viewedAccountID: list.viewedAccountID,
                scope: list.scope
            )
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                BookingList.delete(entry, splits: splits, context: context)
            } label: {
                Label(L("Löschen", "Delete"), systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button {
                editing = entry
            } label: {
                Label(L("Bearbeiten", "Edit"), systemImage: "pencil")
            }
            .appAccentTint()
        }
    }
}

/// One booking row.
struct TransactionRow: View {
    let entry: LedgerEntry
    var accounts: [Account] = []
    var holdings: [PortfolioHolding] = []
    var ledgerEntries: [LedgerEntry] = []
    var viewedAccountID: UUID? = nil
    var scope: BookingScope = .combined

    var body: some View {
        // Classification and sale lookups are costly, so each row resolves them once.
        let category = category
        let amount = displayAmount(for: category)
        let paint = paint(category: category, amount: amount)
        return HStack(spacing: 12) {
            AppSymbolImage(name: BookingSymbol.name(for: entry, category: category))
                .frame(width: 28)
                .foregroundStyle(paint.iconColor)
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.title)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                Text("\(category.label) · \(AppDate.numeric(entry.date))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            BookingAmountStack(amount: amount, amountColor: paint.amountColor, difference: paint.differenceCents)
        }
    }

    private var category: BookingCategory {
        BookingClassification.category(of: entry, accounts: accounts, viewedAccountID: viewedAccountID)
    }

    /// The amount shown for the booking in the current scope.
    private func displayAmount(for category: BookingCategory) -> Int {
        let signed = BookingClassification.signedAmount(of: entry, category: category, viewedAccountID: viewedAccountID)
        return BookingClassification.displayedAmount(signed, category: category, scope: scope)
    }

    /// The colors and the difference line of the booking.
    private func paint(category: BookingCategory, amount: Int) -> BookingPaint {
        BookingClassification.paint(
            category: category,
            signed: amount,
            scope: scope,
            differenceCents: difference(for: category)
        )
    }

    /// The realized sale result, or what remains of an expense after refunds.
    private func difference(for category: BookingCategory) -> Int? {
        switch category {
        case .portfolioSale:
            return HoldingMaintenance.saleEconomics(for: entry, holdings: holdings)?.differenceCents
        case .expense:
            return RefundLinkStore.realExpenseCents(of: entry, entries: ledgerEntries)
        default:
            return nil
        }
    }
}

/// An amount with its difference line.
struct BookingAmountStack: View {
    let amount: Int
    let amountColor: Color
    let difference: Int?
    var amountFont: Font = .body
    var differenceFont: Font = .caption
    var showsExplicitSign: Bool = false

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(showsExplicitSign ? Money.signed(cents: amount) : Money.string(cents: amount))
                .font(amountFont)
                .foregroundStyle(amountColor)
                .monospacedDigit()
            if let difference {
                Text(Money.signed(cents: difference))
                    .font(differenceFont)
                    .foregroundStyle(BookingClassification.differenceColor(difference))
                    .monospacedDigit()
            }
        }
    }
}
