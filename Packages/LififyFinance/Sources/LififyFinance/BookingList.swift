import Foundation
import LififyCore
import SwiftData

/// The bookings screen's data in the chosen scope: periods, accounts, and the search.
///
/// `TransactionsView` and the bookings of the finance overview read their list from it.
@MainActor
public struct BookingList {
    public let accounts: [Account]
    public let entries: [LedgerEntry]
    /// The salary or calendar periods of the data.
    public let periods: [ForecastPeriod]
    /// The period chosen in the filter.
    public let period: ForecastPeriod?
    /// The account chosen in the filter, or `nil` for all accounts.
    public let account: Account?
    /// Whether the depot is shown instead of the cash accounts.
    public let showsDepot: Bool

    /// Reads the scope from the filters; the periods are built once.
    public init(accounts: [Account], entries: [LedgerEntry], forecasts: [IncomeForecast], filters: FinanceFilterStore) {
        self.accounts = accounts
        self.entries = entries
        self.periods = FinancePeriods.all(entries: entries, forecasts: forecasts, accounts: accounts)
        self.period = filters.period(in: periods)
        self.account = filters.account(in: accounts.filter { $0.kind != .savingsGroup })
        self.showsDepot = filters.showsDepot
    }

    /// The accounts the filter offers: all but savings groups.
    public var filterAccounts: [Account] {
        accounts.filter { $0.kind != .savingsGroup }
    }

    /// Which bookings the scope colors as its own: depot, one account, or all.
    public var scope: BookingScope {
        if showsDepot { return .depot }
        return account == nil ? .combined : .account
    }

    /// The account a row is seen from: none in the depot.
    public var viewedAccountID: UUID? {
        showsDepot ? nil : account?.id
    }

    /// The bookings of the scope whose title or note contains the search.
    ///
    /// - Parameter query: The search text; an empty text keeps every booking.
    public func bookings(matching query: String) -> [LedgerEntry] {
        Self.filter(entries, period: period, account: account, accounts: accounts, showsDepot: showsDepot, query: query)
    }

    /// Keeps the bookings of a period and account (or the depot) whose title or note contains a text.
    ///
    /// - Parameters:
    ///   - entries: All bookings.
    ///   - period: The period, or `nil` for any.
    ///   - account: The account, or `nil` for all.
    ///   - accounts: All accounts, to find the depots.
    ///   - showsDepot: Whether only depot bookings count.
    ///   - query: The search text, matched as given.
    public static func filter(
        _ entries: [LedgerEntry], period: ForecastPeriod?, account: Account?, accounts: [Account],
        showsDepot: Bool, query: String
    ) -> [LedgerEntry] {
        let depotIDs = showsDepot ? Set(accounts.filter { $0.kind == .portfolio }.map(\.id)) : []
        return entries.filter { entry in
            guard FinancePeriods.includes(entry, period: period, account: account, depotIDs: depotIDs) else { return false }
            guard !query.isEmpty else { return true }
            return entry.title.localizedCaseInsensitiveContains(query)
                || entry.notes.localizedCaseInsensitiveContains(query)
        }
    }

    /// Deletes a booking with its splits, icon, refund links, and forecast assignments.
    public static func delete(_ entry: LedgerEntry, splits: [TransactionSplit], context: ModelContext) {
        splits.filter { $0.transactionID == entry.id }.forEach { context.delete($0) }
        IconPreferenceStore.remove(for: entry.id)
        RefundLinkStore.removeAll(touching: entry.id)
        TransferForecastAssignmentStore.clear(entryID: entry.id)
        ForecastPeriodLinkStore.clear(entryID: entry.id)
        IncomeAssignmentStore.clear(entryID: entry.id)
        context.delete(entry)
        try? context.save()
    }
}
