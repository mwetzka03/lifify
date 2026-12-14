import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftUI

/// The destinations inside Finance.
enum FinanceRoute: Hashable, Codable {
    case income
    case expenses
    case incomeForecasts
    case transferForecasts
    case fixedCosts
    case variableCosts
    case shopping
    case transactions
    case budgetPools
    case debts
    case expenseGroups
    case portfolio
    case savingsPlans
    case portfolioShares
    case periodReview
    case rebalancing
    case fixedCostYear
    case spendingCalendar
    case fundCosts
    case benchmark
    case rebalanceBalancing
    case financeMore
    case depotMore
}

/// One link to a finance area.
struct FinanceMoreLink: Identifiable, Equatable {
    var title: String
    var symbol: String
    var route: FinanceRoute
    var id: FinanceRoute { route }
}

/// Titles and type for Weitere Bereiche. The row type matches the finance tiles.
enum FinanceMoreDirectory {
    static let title = Strings.General.more
    static let sectionFontName = "headline"
    static let rowFontName = "body"
    static let chevronFontName = "footnote"
    static let rowVerticalPadding: CGFloat = 14
    static let rowHorizontalPadding: CGFloat = 16
    /// Space between Weitere Bereiche and the next finance section.
    static let sectionSpacing: CGFloat = 4

    static var rows: [FinanceMoreLink] {
        [
            FinanceMoreLink(title: Strings.Finance.budgetPools, symbol: "tray.full", route: .budgetPools),
            FinanceMoreLink(title: Strings.Finance.expenseGroups, symbol: "square.stack.3d.up", route: .expenseGroups),
            FinanceMoreLink(title: Strings.Finance.debts, symbol: "person.2", route: .debts),
            FinanceMoreLink(title: Strings.General.periodReview, symbol: "calendar.badge.clock", route: .periodReview),
            FinanceMoreLink(title: Strings.Finance.spendingCalendar, symbol: "calendar", route: .spendingCalendar)
        ]
    }
}

/// Labels of the finance tiles.
enum FinanceTileCopy {
    static var shopping: String { Strings.Finance.shoppingList }
    static var applied: String { Strings.Finance.applied }
    static var planned: String { Strings.Finance.planned }
}

/// Shows the screen of a route.
struct FinanceRouteScreen: View {
    let route: FinanceRoute

    var body: some View {
        switch route {
        case .income:
            FilteredLedgerView(kind: .income)
        case .expenses:
            FilteredLedgerView(kind: .expense)
        case .incomeForecasts:
            FilteredLedgerView(kind: .income)
        case .transferForecasts:
            TransferForecastsView()
        case .fixedCosts:
            FixedCostsView()
        case .variableCosts:
            VariableBudgetsView()
        case .shopping:
            ShoppingListView()
        case .transactions:
            TransactionsView()
        case .budgetPools:
            BudgetPoolsView()
        case .debts:
            DebtsView()
        case .expenseGroups:
            ExpenseGroupsView()
        case .portfolio:
            PortfolioView()
        case .savingsPlans:
            SavingsPlansView()
        case .portfolioShares:
            PortfolioShareChartView()
        case .periodReview:
            PeriodReviewView()
        case .rebalancing:
            RebalancingView()
        case .fixedCostYear:
            FixedCostYearView()
        case .spendingCalendar:
            SpendingCalendarView()
        case .fundCosts:
            FundCostView()
        case .benchmark:
            DepotBenchmarkView()
        case .rebalanceBalancing:
            RebalanceBalancingView()
        case .financeMore:
            FinanceMoreView()
        case .depotMore:
            DepotToolsView()
        }
    }
}

/// The further finance areas on a page of their own, so the finance page keeps one link to them.
struct FinanceMoreView: View {
    var body: some View {
        AppForm {
            Section {
                ForEach(FinanceMoreDirectory.rows) { link in
                    NavigationLink(value: link.route) { Label(link.title, systemImage: link.symbol) }
                }
            }
            .appGlassRow()
        }
        .navigationTitle(FinanceMoreDirectory.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
