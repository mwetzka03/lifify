import Foundation

// Generated from the language files; the texts live in Resources/de.lproj/Finance.strings and
// Resources/en.lproj/Finance.strings. Each name is the key of one text there.

public extension Strings {
    /// The finance texts. A constant is a plain text; a function fills the text's values in order.
    enum Finance {
        public static func new(_ v1: Any) -> String { Localizer.format("Finance", "new", v1) }
        public static func edit(_ v1: Any) -> String { Localizer.format("Finance", "edit", v1) }
        public static var portfolioBuysSalesAndSavingsPlans: String { Localizer.text("Finance", "portfolioBuysSalesAndSavingsPlans") }
        public static var pleaseEnterATitle: String { Localizer.text("Finance", "pleaseEnterATitle") }
        public static var pleaseEnterAValidAmount: String { Localizer.text("Finance", "pleaseEnterAValidAmount") }
        public static var aTransferNeedsTwoDifferentAccounts: String { Localizer.text("Finance", "aTransferNeedsTwoDifferentAccounts") }
        public static var chooseAnAccountAndAPortfolio: String { Localizer.text("Finance", "chooseAnAccountAndAPortfolio") }
        public static var chooseAPortfolioAndAnAccount: String { Localizer.text("Finance", "chooseAPortfolioAndAnAccount") }
        public static var aTransferDoesNotUseThe: String { Localizer.text("Finance", "aTransferDoesNotUseThe") }
        public static var pleaseSelectAnAccount: String { Localizer.text("Finance", "pleaseSelectAnAccount") }
        public static var thePortfolioIsNotAvailableFor: String { Localizer.text("Finance", "thePortfolioIsNotAvailableFor") }
        public static var pleaseChooseTheOriginalExpense: String { Localizer.text("Finance", "pleaseChooseTheOriginalExpense") }
        public static var everySplitNeedsATargetAnd: String { Localizer.text("Finance", "everySplitNeedsATargetAnd") }
        public static var variableSplitsMustEqualTheTotal: String { Localizer.text("Finance", "variableSplitsMustEqualTheTotal") }
        public static var poolSplitsMustEqualTheTotal: String { Localizer.text("Finance", "poolSplitsMustEqualTheTotal") }
        public static var variableSplitsCannotAlsoBeAssigned: String { Localizer.text("Finance", "variableSplitsCannotAlsoBeAssigned") }
        public static var income: String { Localizer.text("Finance", "income") }
        public static var noMatchingIncome: String { Localizer.text("Finance", "noMatchingIncome") }
        public static var incomeForecasts: String { Localizer.text("Finance", "incomeForecasts") }
        public static var noOpenForecasts: String { Localizer.text("Finance", "noOpenForecasts") }
        public static var alreadyInIncome: String { Localizer.text("Finance", "alreadyInIncome") }
        public static var noExpenses: String { Localizer.text("Finance", "noExpenses") }
        public static var variableBudgets: String { Localizer.text("Finance", "variableBudgets") }
        public static var nothingSpent: String { Localizer.text("Finance", "nothingSpent") }
        public static var budgetPools: String { Localizer.text("Finance", "budgetPools") }
        public static var purchasesAndSavingsPlans: String { Localizer.text("Finance", "purchasesAndSavingsPlans") }
        public static var noPurchasesInThisPeriod: String { Localizer.text("Finance", "noPurchasesInThisPeriod") }
        public static var theTotalIsExternalIncomePlus: String { Localizer.text("Finance", "theTotalIsExternalIncomePlus") }
        public static var withoutAnActiveIncomeForecastVariable: String { Localizer.text("Finance", "withoutAnActiveIncomeForecastVariable") }
        public static var total: String { Localizer.text("Finance", "total") }
        public static var noPeriodYet: String { Localizer.text("Finance", "noPeriodYet") }
        public static var createAnAccountAndAPrimary: String { Localizer.text("Finance", "createAnAccountAndAPrimary") }
        public static var searchForecasts: String { Localizer.text("Finance", "searchForecasts") }
        public static var addForecast: String { Localizer.text("Finance", "addForecast") }
        public static var thereAreNoForecastsInThis: String { Localizer.text("Finance", "thereAreNoForecastsInThis") }
        public static var noForecastFound: String { Localizer.text("Finance", "noForecastFound") }
        public static var forecasts: String { Localizer.text("Finance", "forecasts") }
        public static var searchTransactions: String { Localizer.text("Finance", "searchTransactions") }
        public static var addTransaction: String { Localizer.text("Finance", "addTransaction") }
        public static var thereAreNoTransactionsInThis: String { Localizer.text("Finance", "thereAreNoTransactionsInThis") }
        public static var noTransactionFound: String { Localizer.text("Finance", "noTransactionFound") }
        public static var difference: String { Localizer.text("Finance", "difference") }
        public static var forecast: String { Localizer.text("Finance", "forecast") }
        public static var openingBalance: String { Localizer.text("Finance", "openingBalance") }
        public static var closingBalance: String { Localizer.text("Finance", "closingBalance") }
        public static var closingBalanceForecast: String { Localizer.text("Finance", "closingBalanceForecast") }
        public static var fixedCosts: String { Localizer.text("Finance", "fixedCosts") }
        public static var variableCosts: String { Localizer.text("Finance", "variableCosts") }
        public static var savingsPlans: String { Localizer.text("Finance", "savingsPlans") }
        public static var booked: String { Localizer.text("Finance", "booked") }
        public static var liquid: String { Localizer.text("Finance", "liquid") }
        public static var incomeForecast: String { Localizer.text("Finance", "incomeForecast") }
        public static var transferForecast: String { Localizer.text("Finance", "transferForecast") }
        public static var savingsPlan: String { Localizer.text("Finance", "savingsPlan") }
        public static var fixedCost: String { Localizer.text("Finance", "fixedCost") }
        public static var variableCost: String { Localizer.text("Finance", "variableCost") }
        public static var netWorth: String { Localizer.text("Finance", "netWorth") }
        public static var shoppingList: String { Localizer.text("Finance", "shoppingList") }
        public static var expenseForecasts: String { Localizer.text("Finance", "expenseForecasts") }
        public static var transferNotIncludedInTheTotal: String { Localizer.text("Finance", "transferNotIncludedInTheTotal") }
        public static func dividend(_ v1: Any) -> String { Localizer.format("Finance", "dividend", v1) }
        public static var notInTheTotal: String { Localizer.text("Finance", "notInTheTotal") }
        public static var noIncomeInThisPeriod: String { Localizer.text("Finance", "noIncomeInThisPeriod") }
        public static var noExpensesInThisPeriod: String { Localizer.text("Finance", "noExpensesInThisPeriod") }
        public static var expenseGroups: String { Localizer.text("Finance", "expenseGroups") }
        public static var debts: String { Localizer.text("Finance", "debts") }
        public static var spendingCalendar: String { Localizer.text("Finance", "spendingCalendar") }
        public static var applied: String { Localizer.text("Finance", "applied") }
        public static var planned: String { Localizer.text("Finance", "planned") }
        public static var repayment: String { Localizer.text("Finance", "repayment") }
        public static func splitExpenseOpen(_ v1: Any) -> String { Localizer.format("Finance", "splitExpenseOpen", v1) }
        public static var splitExpenseRepaid: String { Localizer.text("Finance", "splitExpenseRepaid") }
        public static var contact: String { Localizer.text("Finance", "contact") }
        public static var amount: String { Localizer.text("Finance", "amount") }
        public static var direction: String { Localizer.text("Finance", "direction") }
        public static var date: String { Localizer.text("Finance", "date") }
        public static var newDebt: String { Localizer.text("Finance", "newDebt") }
        public static var benchmarkMsciWorld: String { Localizer.text("Finance", "benchmarkMsciWorld") }
        public static var depotTimeWeighted: String { Localizer.text("Finance", "depotTimeWeighted") }
        public static var difference2: String { Localizer.text("Finance", "difference2") }
        public static var returnInThePeriod: String { Localizer.text("Finance", "returnInThePeriod") }
        public static var timeWeightedDepositsAndWithdrawalsDo: String { Localizer.text("Finance", "timeWeightedDepositsAndWithdrawalsDo") }
        public static var depot: String { Localizer.text("Finance", "depot") }
        public static func pts(_ v1: Any) -> String { Localizer.format("Finance", "pts", v1) }
        public static var theIndexPricesCouldNotBe: String { Localizer.text("Finance", "theIndexPricesCouldNotBe") }
        public static var loadingIndexPrices: String { Localizer.text("Finance", "loadingIndexPrices") }
        public static var thereAreNoDepotValuesFor: String { Localizer.text("Finance", "thereAreNoDepotValuesFor") }
        public static var n1M: String { Localizer.text("Finance", "n1M") }
        public static var ytd: String { Localizer.text("Finance", "ytd") }
        public static var n1Y: String { Localizer.text("Finance", "n1Y") }
        public static var n3Y: String { Localizer.text("Finance", "n3Y") }
        public static var n5Y: String { Localizer.text("Finance", "n5Y") }
        public static var noExpenseGroups: String { Localizer.text("Finance", "noExpenseGroups") }
        public static var noTransactionAssignedYet: String { Localizer.text("Finance", "noTransactionAssignedYet") }
        public static var remove: String { Localizer.text("Finance", "remove") }
        public static var theGroupAppliesOnlyHereThe: String { Localizer.text("Finance", "theGroupAppliesOnlyHereThe") }
        public static var note: String { Localizer.text("Finance", "note") }
        public static var assignTransactions: String { Localizer.text("Finance", "assignTransactions") }
        public static var iPayAShareToo: String { Localizer.text("Finance", "iPayAShareToo") }
        public static var splitEqually: String { Localizer.text("Finance", "splitEqually") }
        public static var share: String { Localizer.text("Finance", "share") }
        public static var addPerson: String { Localizer.text("Finance", "addPerson") }
        public static var whoOwesYouWhat: String { Localizer.text("Finance", "whoOwesYouWhat") }
        public static var eachShareBecomesADebtOwed: String { Localizer.text("Finance", "eachShareBecomesADebtOwed") }
        public static var splitExpense: String { Localizer.text("Finance", "splitExpense") }
        public static var split: String { Localizer.text("Finance", "split") }
        public static var thatDoesnTFit: String { Localizer.text("Finance", "thatDoesnTFit") }
        public static var eachPersonNeedsANameAnd: String { Localizer.text("Finance", "eachPersonNeedsANameAnd") }
        public static var theRepaymentIsBookedAsA: String { Localizer.text("Finance", "theRepaymentIsBookedAsA") }
        public static var bookRepayment: String { Localizer.text("Finance", "bookRepayment") }
        public static var book: String { Localizer.text("Finance", "book") }
        public static var weightedCostRatio: String { Localizer.text("Finance", "weightedCostRatio") }
        public static var costPerYear: String { Localizer.text("Finance", "costPerYear") }
        public static func withoutACostRatioNotCounted(_ v1: Any) -> String { Localizer.format("Finance", "withoutACostRatioNotCounted", v1) }
        public static var funds: String { Localizer.text("Finance", "funds") }
        public static var onOpeningLififyFetchesTheOngoing: String { Localizer.text("Finance", "onOpeningLififyFetchesTheOngoing") }
        public static var costRatio: String { Localizer.text("Finance", "costRatio") }
        public static func perYear(_ v1: Any, _ v2: Any) -> String { Localizer.format("Finance", "perYear", v1, v2) }
        public static var yourFundsHardlyHoldTheSame: String { Localizer.text("Finance", "yourFundsHardlyHoldTheSame") }
        public static var whichEtfsBuyTheSame: String { Localizer.text("Finance", "whichEtfsBuyTheSame") }
        public static var overlap: String { Localizer.text("Finance", "overlap") }
        public static var forEachPairLififyAddsUp: String { Localizer.text("Finance", "forEachPairLififyAddsUp") }
        public static func pairsWithoutOverlapAreHidden(_ v1: Any) -> String { Localizer.format("Finance", "pairsWithoutOverlapAreHidden", v1) }
        public static func sharedCompanies(_ v1: Any) -> String { Localizer.format("Finance", "sharedCompanies", v1) }
        public static var strongTheTwoMostlyBuyThe: String { Localizer.text("Finance", "strongTheTwoMostlyBuyThe") }
        public static var mediumANoticeableSharedPart: String { Localizer.text("Finance", "mediumANoticeableSharedPart") }
        public static var lowTheyComplementEachOther: String { Localizer.text("Finance", "lowTheyComplementEachOther") }
        public static var quantity: String { Localizer.text("Finance", "quantity") }
        public static var typeText: String { Localizer.text("Finance", "typeText") }
        public static var individualPosition: String { Localizer.text("Finance", "individualPosition") }
        public static var purchase: String { Localizer.text("Finance", "purchase") }
        public static var sale: String { Localizer.text("Finance", "sale") }
        public static var asOf: String { Localizer.text("Finance", "asOf") }
        public static var forecast2: String { Localizer.text("Finance", "forecast2") }
        public static var priceForecast: String { Localizer.text("Finance", "priceForecast") }
        public static var price: String { Localizer.text("Finance", "price") }
        public static var purchasePrice: String { Localizer.text("Finance", "purchasePrice") }
        /// Label of the time a position's price stands for (provider quote time).
        public static var updated: String { Localizer.text("Finance", "updated") }
        public static var unit: String { Localizer.text("Finance", "unit") }
        public static var individualPositions: String { Localizer.text("Finance", "individualPositions") }
        public static var buyMore: String { Localizer.text("Finance", "buyMore") }
        public static var sell: String { Localizer.text("Finance", "sell") }
        public static var portfolioGift: String { Localizer.text("Finance", "portfolioGift") }
        public static var openingPosition: String { Localizer.text("Finance", "openingPosition") }
        public static var currentPriceFallback: String { Localizer.text("Finance", "currentPriceFallback") }
        public static var lififyLooksUpTheCurrentPrice: String { Localizer.text("Finance", "lififyLooksUpTheCurrentPrice") }
        public static var holding: String { Localizer.text("Finance", "holding") }
        public static var portfolioName: String { Localizer.text("Finance", "portfolioName") }
        public static var aPositionNeedsAPortfolioAccount: String { Localizer.text("Finance", "aPositionNeedsAPortfolioAccount") }
        public static var linkedCheckingAccount: String { Localizer.text("Finance", "linkedCheckingAccount") }
        public static var portfolioAccount: String { Localizer.text("Finance", "portfolioAccount") }
        public static var debitThePurchaseFromAChecking: String { Localizer.text("Finance", "debitThePurchaseFromAChecking") }
        public static var checkingAccount: String { Localizer.text("Finance", "checkingAccount") }
        public static var searchStock: String { Localizer.text("Finance", "searchStock") }
        public static var selected: String { Localizer.text("Finance", "selected") }
        public static var pleaseCheckAllValues: String { Localizer.text("Finance", "pleaseCheckAllValues") }
        public static var enterAValidTwelveCharacterIsin: String { Localizer.text("Finance", "enterAValidTwelveCharacterIsin") }
        public static var selectAStockFromTheSuggestions: String { Localizer.text("Finance", "selectAStockFromTheSuggestions") }
        public static var aPortfolioMustBeLinkedTo: String { Localizer.text("Finance", "aPortfolioMustBeLinkedTo") }
        public static var buy: String { Localizer.text("Finance", "buy") }
        public static var noMatchingStockFound: String { Localizer.text("Finance", "noMatchingStockFound") }
        public static var theStockSearchFailed: String { Localizer.text("Finance", "theStockSearchFailed") }
        public static var theCurrentPriceCouldNotBe: String { Localizer.text("Finance", "theCurrentPriceCouldNotBe") }
        public static var enterPrice: String { Localizer.text("Finance", "enterPrice") }
        public static var buyMore2: String { Localizer.text("Finance", "buyMore2") }
        public static var transfer: String { Localizer.text("Finance", "transfer") }
        public static var noDebitFromTheCheckingAccount: String { Localizer.text("Finance", "noDebitFromTheCheckingAccount") }
        public static var percent: String { Localizer.text("Finance", "percent") }
        public static func thatIsShares(_ v1: Any) -> String { Localizer.format("Finance", "thatIsShares", v1) }
        public static var fee: String { Localizer.text("Finance", "fee") }
        public static var theFeeAppliesOnceToThis: String { Localizer.text("Finance", "theFeeAppliesOnceToThis") }
        public static var aNonLiquidPortfolioAccountIs: String { Localizer.text("Finance", "aNonLiquidPortfolioAccountIs") }
        public static var theSaleProceedsGoToThis: String { Localizer.text("Finance", "theSaleProceedsGoToThis") }
        public static var enterAPercentageBetween0And: String { Localizer.text("Finance", "enterAPercentageBetween0And") }
        public static var checkTheQuantityAndPrice: String { Localizer.text("Finance", "checkTheQuantityAndPrice") }
        public static var youCannotSellMoreThanThe: String { Localizer.text("Finance", "youCannotSellMoreThanThe") }
        public static var checkTheFee: String { Localizer.text("Finance", "checkTheFee") }
        public static var theFeeIsHigherThanThe: String { Localizer.text("Finance", "theFeeIsHigherThanThe") }
        public static var selectACheckingAccount: String { Localizer.text("Finance", "selectACheckingAccount") }
        public static var sell2: String { Localizer.text("Finance", "sell2") }
        public static var sort: String { Localizer.text("Finance", "sort") }
        public static var holding2: String { Localizer.text("Finance", "holding2") }
        public static var refreshQuotes: String { Localizer.text("Finance", "refreshQuotes") }
        public static var noHoldings: String { Localizer.text("Finance", "noHoldings") }
        public static var normal: String { Localizer.text("Finance", "normal") }
        public static var deepAnalysis: String { Localizer.text("Finance", "deepAnalysis") }
        public static var companies: String { Localizer.text("Finance", "companies") }
        public static var countries: String { Localizer.text("Finance", "countries") }
        public static var sectors: String { Localizer.text("Finance", "sectors") }
        public static var currencies: String { Localizer.text("Finance", "currencies") }
        public static var thereAreNoSharesWithoutHoldings: String { Localizer.text("Finance", "thereAreNoSharesWithoutHoldings") }
        public static var loadingFundHoldings: String { Localizer.text("Finance", "loadingFundHoldings") }
        public static var shares: String { Localizer.text("Finance", "shares") }
        public static var calculatingTheDeepAnalysis: String { Localizer.text("Finance", "calculatingTheDeepAnalysis") }
        public static var view: String { Localizer.text("Finance", "view") }
        public static var split2: String { Localizer.text("Finance", "split2") }
        public static var etfOverlap: String { Localizer.text("Finance", "etfOverlap") }
        public static var tapAShare: String { Localizer.text("Finance", "tapAShare") }
        public static var notStated: String { Localizer.text("Finance", "notStated") }
        public static var other: String { Localizer.text("Finance", "other") }
        public static var theListCombinesEntriesBelow0: String { Localizer.text("Finance", "theListCombinesEntriesBelow0") }
        public static var singleStocksAndHoldingsTheList: String { Localizer.text("Finance", "singleStocksAndHoldingsTheList") }
        public static func leveragedEtfsCountWithTheirLeverage(_ v1: Any) -> String { Localizer.format("Finance", "leveragedEtfsCountWithTheirLeverage", v1) }
        public static func shownAsOneEntryWithoutHoldings(_ v1: Any) -> String { Localizer.format("Finance", "shownAsOneEntryWithoutHoldings", v1) }
        public static func theHoldingsListHasNoSuch(_ v1: Any) -> String { Localizer.format("Finance", "theHoldingsListHasNoSuch", v1) }
        public static var refreshTheDataOrLoadYour: String { Localizer.text("Finance", "refreshTheDataOrLoadYour") }
        public static var scenarioWithHistoricEtfReturn: String { Localizer.text("Finance", "scenarioWithHistoricEtfReturn") }
        public static func cost(_ v1: Any) -> String { Localizer.format("Finance", "cost", v1) }
        public static var withSales: String { Localizer.text("Finance", "withSales") }
        public static var throughSavings: String { Localizer.text("Finance", "throughSavings") }
        public static var balancing: String { Localizer.text("Finance", "balancing") }
        public static var anchor: String { Localizer.text("Finance", "anchor") }
        public static var noAnchor: String { Localizer.text("Finance", "noAnchor") }
        public static var theAnchorStaysAsItIs: String { Localizer.text("Finance", "theAnchorStaysAsItIs") }
        public static var buy2: String { Localizer.text("Finance", "buy2") }
        public static var positions: String { Localizer.text("Finance", "positions") }
        public static func aPositionIsWithinRangeUp(_ v1: Any) -> String { Localizer.format("Finance", "aPositionIsWithinRangeUp", v1) }
        public static func nowTarget(_ v1: Any, _ v2: Any) -> String { Localizer.format("Finance", "nowTarget", v1, v2) }
        public static func buy3(_ v1: Any) -> String { Localizer.format("Finance", "buy3", v1) }
        public static func sell3(_ v1: Any) -> String { Localizer.format("Finance", "sell3", v1) }
        public static var withinRange: String { Localizer.text("Finance", "withinRange") }
        public static var savingsPerWeek: String { Localizer.text("Finance", "savingsPerWeek") }
        public static var atMostPerWeek: String { Localizer.text("Finance", "atMostPerWeek") }
        public static var ofThatForTheAnchor: String { Localizer.text("Finance", "ofThatForTheAnchor") }
        public static var alsoSaveIntoStocks: String { Localizer.text("Finance", "alsoSaveIntoStocks") }
        public static var alsoSaveIntoCrypto: String { Localizer.text("Finance", "alsoSaveIntoCrypto") }
        public static var savingsBudget: String { Localizer.text("Finance", "savingsBudget") }
        public static var etfsAreAlwaysSavedAMonth: String { Localizer.text("Finance", "etfsAreAlwaysSavedAMonth") }
        public static func todayAfterwards(_ v1: Any, _ v2: Any) -> String { Localizer.format("Finance", "todayAfterwards", v1, v2) }
        public static var withoutMoneyPerWeekOrA: String { Localizer.text("Finance", "withoutMoneyPerWeekOrA") }
        public static var theTargetsAreAlreadyMetThe: String { Localizer.text("Finance", "theTargetsAreAlreadyMetThe") }
        public static func withAWeekTheTargetsAre(_ v1: Any, _ v2: Any, _ v3: Any) -> String { Localizer.format("Finance", "withAWeekTheTargetsAre", v1, v2, v3) }
        public static var withThisAmountItTakesMore: String { Localizer.text("Finance", "withThisAmountItTakesMore") }
        public static func notSaved(_ v1: Any) -> String { Localizer.format("Finance", "notSaved", v1) }
        public static func noTargetSoOnlyASale(_ v1: Any) -> String { Localizer.format("Finance", "noTargetSoOnlyASale", v1) }
        public static var nothingIsStoredYouChangeThe: String { Localizer.text("Finance", "nothingIsStoredYouChangeThe") }
        public static var rebalancingTolerance: String { Localizer.text("Finance", "rebalancingTolerance") }
        public static var rebalancing: String { Localizer.text("Finance", "rebalancing") }
        public static var setWhichPercentOfTheDepot: String { Localizer.text("Finance", "setWhichPercentOfTheDepot") }
        public static var useTodaySSplitAsTarget: String { Localizer.text("Finance", "useTodaySSplitAsTarget") }
        public static func today(_ v1: Any, _ v2: Any) -> String { Localizer.format("Finance", "today", v1, v2) }
        public static var targetPerAssetClass: String { Localizer.text("Finance", "targetPerAssetClass") }
        public static func totalItShouldAddUpTo(_ v1: Any) -> String { Localizer.format("Finance", "totalItShouldAddUpTo", v1) }
        public static var spreadOverPositionsAutomatically: String { Localizer.text("Finance", "spreadOverPositionsAutomatically") }
        public static var spreadAutomatically: String { Localizer.text("Finance", "spreadAutomatically") }
        public static var eachClassKeepsItsTargetWithin: String { Localizer.text("Finance", "eachClassKeepsItsTargetWithin") }
        public static var notes: String { Localizer.text("Finance", "notes") }
        public static func todayOfTheClassDepotTarget(_ v1: Any, _ v2: Any) -> String { Localizer.format("Finance", "todayOfTheClassDepotTarget", v1, v2) }
        public static var splitByTodaySWeights: String { Localizer.text("Finance", "splitByTodaySWeights") }
        public static var theseTargetsAreSharesWithinThe: String { Localizer.text("Finance", "theseTargetsAreSharesWithinThe") }
        public static func total2(_ v1: Any) -> String { Localizer.format("Finance", "total2", v1) }
        public static var seeHowToBalance: String { Localizer.text("Finance", "seeHowToBalance") }
        public static var buyAndSellOrThroughSavings: String { Localizer.text("Finance", "buyAndSellOrThroughSavings") }
        public static var addCountry: String { Localizer.text("Finance", "addCountry") }
        public static var targetPerCountry: String { Localizer.text("Finance", "targetPerCountry") }
        public static var shareOfTheWholeDepotCountries: String { Localizer.text("Finance", "shareOfTheWholeDepotCountries") }
        public static func todayWithTargetSplit(_ v1: Any, _ v2: Any) -> String { Localizer.format("Finance", "todayWithTargetSplit", v1, v2) }
        public static func offTarget(_ v1: Any) -> String { Localizer.format("Finance", "offTarget", v1) }
        public static func theClassesAddUpToInstead(_ v1: Any) -> String { Localizer.format("Finance", "theClassesAddUpToInstead", v1) }
        public static func thePositionsAddUpToOf(_ v1: Any, _ v2: Any) -> String { Localizer.format("Finance", "thePositionsAddUpToOf", v1, v2) }
        public static func theTargetSplitGivesTargetToo(_ v1: Any, _ v2: Any, _ v3: Any, _ v4: Any) -> String { Localizer.format("Finance", "theTargetSplitGivesTargetToo", v1, v2, v3, v4) }
        public static func theTargetSplitGivesTargetToo2(_ v1: Any, _ v2: Any, _ v3: Any, _ v4: Any) -> String { Localizer.format("Finance", "theTargetSplitGivesTargetToo2", v1, v2, v3, v4) }
        public static func theCountryTargetsAddUpTo(_ v1: Any) -> String { Localizer.format("Finance", "theCountryTargetsAddUpTo", v1) }
        public static var whatIf: String { Localizer.text("Finance", "whatIf") }
        public static var applyAmount: String { Localizer.text("Finance", "applyAmount") }
        public static var testAmount: String { Localizer.text("Finance", "testAmount") }
        public static var runForALimitedTime: String { Localizer.text("Finance", "runForALimitedTime") }
        public static func runsYears(_ v1: Any) -> String { Localizer.format("Finance", "runsYears", v1) }
        public static var forecastIn: String { Localizer.text("Finance", "forecastIn") }
        public static func y(_ v1: Any) -> String { Localizer.format("Finance", "y", v1) }
        public static var asIs: String { Localizer.text("Finance", "asIs") }
        public static var test: String { Localizer.text("Finance", "test") }
        public static var paidIn: String { Localizer.text("Finance", "paidIn") }
        public static var value: String { Localizer.text("Finance", "value") }
        public static func inYears(_ v1: Any) -> String { Localizer.format("Finance", "inYears", v1) }
        public static var withoutPriceChangesEachExecutionBuys: String { Localizer.text("Finance", "withoutPriceChangesEachExecutionBuys") }
        public static func withTheReturnScenarioOfA(_ v1: Any) -> String { Localizer.format("Finance", "withTheReturnScenarioOfA", v1) }
        public static var noSavingsPlans: String { Localizer.text("Finance", "noSavingsPlans") }
        public static var allActiveSavingsPlans: String { Localizer.text("Finance", "allActiveSavingsPlans") }
        public static var perWeek: String { Localizer.text("Finance", "perWeek") }
        public static var perMonth: String { Localizer.text("Finance", "perMonth") }
        public static var thereIsNoExecutionInThis: String { Localizer.text("Finance", "thereIsNoExecutionInThis") }
        public static var bookedSavingsPlans: String { Localizer.text("Finance", "bookedSavingsPlans") }
        public static var next: String { Localizer.text("Finance", "next") }
        public static var last: String { Localizer.text("Finance", "last") }
        public static var cadence: String { Localizer.text("Finance", "cadence") }
        public static var debitAccount: String { Localizer.text("Finance", "debitAccount") }
        public static var lastExecution: String { Localizer.text("Finance", "lastExecution") }
        public static var editSavingsPlan: String { Localizer.text("Finance", "editSavingsPlan") }
        public static var shoppingListIsEmpty: String { Localizer.text("Finance", "shoppingListIsEmpty") }
        public static var item: String { Localizer.text("Finance", "item") }
        public static var plannedAmount: String { Localizer.text("Finance", "plannedAmount") }
        public static var plannedOn: String { Localizer.text("Finance", "plannedOn") }
        public static var purchased: String { Localizer.text("Finance", "purchased") }
        public static var noTransactionIsAssignedYet: String { Localizer.text("Finance", "noTransactionIsAssignedYet") }
        public static var planForASalaryPeriod: String { Localizer.text("Finance", "planForASalaryPeriod") }
        public static var newItem: String { Localizer.text("Finance", "newItem") }
        public static var later: String { Localizer.text("Finance", "later") }
        public static var assignment: String { Localizer.text("Finance", "assignment") }
        public static var pool: String { Localizer.text("Finance", "pool") }
        public static var assignedAutomaticallyOnImport: String { Localizer.text("Finance", "assignedAutomaticallyOnImport") }
        public static var newFromNotifications: String { Localizer.text("Finance", "newFromNotifications") }
        public static var theseBookingsGotAFixedCost: String { Localizer.text("Finance", "theseBookingsGotAFixedCost") }
        public static var bookedFromNotificationsSinceTheApp: String { Localizer.text("Finance", "bookedFromNotificationsSinceTheApp") }
        public static var carryover: String { Localizer.text("Finance", "carryover") }
        public static var noBudgetPools: String { Localizer.text("Finance", "noBudgetPools") }
        public static var current: String { Localizer.text("Finance", "current") }
        public static var remaining: String { Localizer.text("Finance", "remaining") }
        public static var scalable: String { Localizer.text("Finance", "scalable") }
        public static var yes: String { Localizer.text("Finance", "yes") }
        public static var no: String { Localizer.text("Finance", "no") }
        public static var nothingIsAssignedInThisPeriod: String { Localizer.text("Finance", "nothingIsAssignedInThisPeriod") }
        public static var unlink: String { Localizer.text("Finance", "unlink") }
        public static var theseAreTheBookingsAssignedTo: String { Localizer.text("Finance", "theseAreTheBookingsAssignedTo") }
        public static var assignTransaction: String { Localizer.text("Finance", "assignTransaction") }
        public static var aPoolIsABudgetFor: String { Localizer.text("Finance", "aPoolIsABudgetFor") }
        public static var newPool: String { Localizer.text("Finance", "newPool") }
        public static var editPool: String { Localizer.text("Finance", "editPool") }
        public static var noFreeTransactions: String { Localizer.text("Finance", "noFreeTransactions") }
        public static var transactionsThatAreNotYetAssigned: String { Localizer.text("Finance", "transactionsThatAreNotYetAssigned") }
        public static var contractTerms: String { Localizer.text("Finance", "contractTerms") }
        public static var termEndsOn: String { Localizer.text("Finance", "termEndsOn") }
        public static var renewsBy: String { Localizer.text("Finance", "renewsBy") }
        public static var reminderBefore: String { Localizer.text("Finance", "reminderBefore") }
        public static var contract: String { Localizer.text("Finance", "contract") }
        public static var notice: String { Localizer.text("Finance", "notice") }
        public static var simplyEnds: String { Localizer.text("Finance", "simplyEnds") }
        public static func months(_ v1: Any) -> String { Localizer.format("Finance", "months", v1) }
        public static func cancelByReminderOn(_ v1: Any, _ v2: Any) -> String { Localizer.format("Finance", "cancelByReminderOn", v1, v2) }
        public static var noCancellationNeededTheContractEnds: String { Localizer.text("Finance", "noCancellationNeededTheContractEnds") }
        public static var ended: String { Localizer.text("Finance", "ended") }
        public static var cancelBy: String { Localizer.text("Finance", "cancelBy") }
        public static var renewsOn: String { Localizer.text("Finance", "renewsOn") }
        public static var assignedTransactions: String { Localizer.text("Finance", "assignedTransactions") }
        public static var removeClearsOnlyTheAssignmentThe: String { Localizer.text("Finance", "removeClearsOnlyTheAssignmentThe") }
        public static var noFurtherDebit: String { Localizer.text("Finance", "noFurtherDebit") }
        public static var nextForecasts: String { Localizer.text("Finance", "nextForecasts") }
        public static var relatedBookings: String { Localizer.text("Finance", "relatedBookings") }
        public static var samePayeeOrIbanAlsoWith: String { Localizer.text("Finance", "samePayeeOrIbanAlsoWith") }
        public static var addAsFixedCost: String { Localizer.text("Finance", "addAsFixedCost") }
        public static var create: String { Localizer.text("Finance", "create") }
        public static var noExpenseWithTheSameName: String { Localizer.text("Finance", "noExpenseWithTheSameName") }
        public static var suggestions: String { Localizer.text("Finance", "suggestions") }
        public static var sameNameOrIbanAsThe: String { Localizer.text("Finance", "sameNameOrIbanAsThe") }
        public static var allExpenses: String { Localizer.text("Finance", "allExpenses") }
        public static var theIncomeThenCountsAsA: String { Localizer.text("Finance", "theIncomeThenCountsAsA") }
        public static var chooseExpense: String { Localizer.text("Finance", "chooseExpense") }
        public static var totalPerYear: String { Localizer.text("Finance", "totalPerYear") }
        public static var projectedFromAmountAndCadenceSavings: String { Localizer.text("Finance", "projectedFromAmountAndCadenceSavings") }
        public static var noFixedCosts: String { Localizer.text("Finance", "noFixedCosts") }
        public static var fixedCostsPerYear: String { Localizer.text("Finance", "fixedCostsPerYear") }
        public static var perMonth2: String { Localizer.text("Finance", "perMonth2") }
        public static var openIn: String { Localizer.text("Finance", "openIn") }
        public static var perYear2: String { Localizer.text("Finance", "perYear2") }
        public static var noFurtherDebit2: String { Localizer.text("Finance", "noFurtherDebit2") }
        public static var n1Open: String { Localizer.text("Finance", "n1Open") }
        public static var openText: String { Localizer.text("Finance", "openText") }
        public static var newFixedCost: String { Localizer.text("Finance", "newFixedCost") }
        public static var editFixedCost: String { Localizer.text("Finance", "editFixedCost") }
        public static var none: String { Localizer.text("Finance", "none") }
        public static var firstDueDate: String { Localizer.text("Finance", "firstDueDate") }
        public static var dueRule: String { Localizer.text("Finance", "dueRule") }
        public static var stillOpen: String { Localizer.text("Finance", "stillOpen") }
        public static var assignTransaction2: String { Localizer.text("Finance", "assignTransaction2") }
        public static var anAssignedTransactionReplacesThisForecast: String { Localizer.text("Finance", "anAssignedTransactionReplacesThisForecast") }
        public static var eachAssignedTransactionReducesTheAmount: String { Localizer.text("Finance", "eachAssignedTransactionReducesTheAmount") }
        public static var thisPeriodHasNoMatchingTransaction: String { Localizer.text("Finance", "thisPeriodHasNoMatchingTransaction") }
        public static var anotherTransaction: String { Localizer.text("Finance", "anotherTransaction") }
        public static var transaction: String { Localizer.text("Finance", "transaction") }
        public static var noIncomeForecastsYet: String { Localizer.text("Finance", "noIncomeForecastsYet") }
        public static var noIncomeYet: String { Localizer.text("Finance", "noIncomeYet") }
        public static var noIncomeForecasts: String { Localizer.text("Finance", "noIncomeForecasts") }
        public static var firstPayment: String { Localizer.text("Finance", "firstPayment") }
        public static var newIncomeForecast: String { Localizer.text("Finance", "newIncomeForecast") }
        public static var editIncomeForecast: String { Localizer.text("Finance", "editIncomeForecast") }
        public static var ibanOrNameEGRewe: String { Localizer.text("Finance", "ibanOrNameEGRewe") }
        public static var add: String { Localizer.text("Finance", "add") }
        public static var pickFromBookings: String { Localizer.text("Finance", "pickFromBookings") }
        public static var assignAutomatically: String { Localizer.text("Finance", "assignAutomatically") }
        public static var expensesWhoseRecipientIbanFitsOr: String { Localizer.text("Finance", "expensesWhoseRecipientIbanFitsOr") }
        public static var aRuleBelongsToExactlyOne: String { Localizer.text("Finance", "aRuleBelongsToExactlyOne") }
        public static var payees: String { Localizer.text("Finance", "payees") }
        public static var oneRowPerPayeeTheRecipient: String { Localizer.text("Finance", "oneRowPerPayeeTheRecipient") }
        public static var searchPayees: String { Localizer.text("Finance", "searchPayees") }
        public static var pickPayees: String { Localizer.text("Finance", "pickPayees") }
        public static var add2: String { Localizer.text("Finance", "add2") }
        public static var last2: String { Localizer.text("Finance", "last2") }
        public static var noReviewYet: String { Localizer.text("Finance", "noReviewYet") }
        public static var theReviewAppearsOnceAPeriod: String { Localizer.text("Finance", "theReviewAppearsOnceAPeriod") }
        public static var average: String { Localizer.text("Finance", "average") }
        public static var overview: String { Localizer.text("Finance", "overview") }
        public static var byCategory: String { Localizer.text("Finance", "byCategory") }
        public static var earlierPeriodsAreNeededForA: String { Localizer.text("Finance", "earlierPeriodsAreNeededForA") }
        public static func comparedWithOnlyEarlierPeriods(_ v1: Any) -> String { Localizer.format("Finance", "comparedWithOnlyEarlierPeriods", v1) }
        public static func comparedWithTheLastPeriods(_ v1: Any) -> String { Localizer.format("Finance", "comparedWithTheLastPeriods", v1) }
        public static var subscriptions: String { Localizer.text("Finance", "subscriptions") }
        public static var payments: String { Localizer.text("Finance", "payments") }
        public static var createAHoldingFirstASavings: String { Localizer.text("Finance", "createAHoldingFirstASavings") }
        public static var newSavingsPlan: String { Localizer.text("Finance", "newSavingsPlan") }
        public static var noSpendingOnThisDay: String { Localizer.text("Finance", "noSpendingOnThisDay") }
        public static var noTransferForecasts: String { Localizer.text("Finance", "noTransferForecasts") }
        public static var transferForecasts: String { Localizer.text("Finance", "transferForecasts") }
        public static var to: String { Localizer.text("Finance", "to") }
        public static var firstTransfer: String { Localizer.text("Finance", "firstTransfer") }
        public static var newTransferForecast: String { Localizer.text("Finance", "newTransferForecast") }
        public static var editTransferForecast: String { Localizer.text("Finance", "editTransferForecast") }
        public static var available: String { Localizer.text("Finance", "available") }
        public static var noVariableCosts: String { Localizer.text("Finance", "noVariableCosts") }
        public static var noTransactionsAreAssignedInThis: String { Localizer.text("Finance", "noTransactionsAreAssignedInThis") }
        public static var addBookings: String { Localizer.text("Finance", "addBookings") }
        public static var monthlyAmount: String { Localizer.text("Finance", "monthlyAmount") }
        public static var theAmountIsSplitEvenlyAcross: String { Localizer.text("Finance", "theAmountIsSplitEvenlyAcross") }
        public static var newVariableCost: String { Localizer.text("Finance", "newVariableCost") }
        public static var editVariableCost: String { Localizer.text("Finance", "editVariableCost") }
        public static var bookings: String { Localizer.text("Finance", "bookings") }
        public static var pickedBookingsThenBelongToThis: String { Localizer.text("Finance", "pickedBookingsThenBelongToThis") }
        public static var searchBookings: String { Localizer.text("Finance", "searchBookings") }
        public static var addAccount: String { Localizer.text("Finance", "addAccount") }
        public static var tapToEditAnAccountSwipe: String { Localizer.text("Finance", "tapToEditAnAccountSwipe") }
        public static var main: String { Localizer.text("Finance", "main") }
        public static var accountType: String { Localizer.text("Finance", "accountType") }
        public static var createACheckingAccountFirstA: String { Localizer.text("Finance", "createACheckingAccountFirstA") }
        public static var choose: String { Localizer.text("Finance", "choose") }
        public static var budgetWarnings: String { Localizer.text("Finance", "budgetWarnings") }
        public static var variableCostsAndPools: String { Localizer.text("Finance", "variableCostsAndPools") }
        public static var firstWarning: String { Localizer.text("Finance", "firstWarning") }
        public static var secondWarning: String { Localizer.text("Finance", "secondWarning") }
        public static var dailyBudgetExceeded: String { Localizer.text("Finance", "dailyBudgetExceeded") }
        public static var lififyNotifiesYouWhenAVariable: String { Localizer.text("Finance", "lififyNotifiesYouWhenAVariable") }
        public static var yellowFrom: String { Localizer.text("Finance", "yellowFrom") }
        public static func months2(_ v1: Any) -> String { Localizer.format("Finance", "months2", v1) }
        public static var greenAbove: String { Localizer.text("Finance", "greenAbove") }
        public static var theEmergencyFundMilestoneShowsHow: String { Localizer.text("Finance", "theEmergencyFundMilestoneShowsHow") }
        public static var lockFinanceWithFaceId: String { Localizer.text("Finance", "lockFinanceWithFaceId") }
        public static var showFinanceValuesInWidgets: String { Localizer.text("Finance", "showFinanceValuesInWidgets") }
        public static var lock: String { Localizer.text("Finance", "lock") }
        public static var withTheLockFinanceOpensOnly: String { Localizer.text("Finance", "withTheLockFinanceOpensOnly") }
        public static var refreshHoldings: String { Localizer.text("Finance", "refreshHoldings") }
        public static var theDeepAnalysisCompaniesCountriesSectors: String { Localizer.text("Finance", "theDeepAnalysisCompaniesCountriesSectors") }
        public static var holdings: String { Localizer.text("Finance", "holdings") }
        public static var importFile: String { Localizer.text("Finance", "importFile") }
        public static var removeOwnFile: String { Localizer.text("Finance", "removeOwnFile") }
        public static var noDataPleaseImportAFile: String { Localizer.text("Finance", "noDataPleaseImportAFile") }
        public static var ownFile: String { Localizer.text("Finance", "ownFile") }
        public static var withoutCountriesAndSectors: String { Localizer.text("Finance", "withoutCountriesAndSectors") }
        public static func sourcesCouldNotBeLoaded(_ v1: Any) -> String { Localizer.format("Finance", "sourcesCouldNotBeLoaded", v1) }
        public static var noHoldingsListWasFoundIn: String { Localizer.text("Finance", "noHoldingsListWasFoundIn") }
        public static var notBookedYet: String { Localizer.text("Finance", "notBookedYet") }
        public static var thisDayHasMoreRowsIn: String { Localizer.text("Finance", "thisDayHasMoreRowsIn") }
        public static var similarTransactions: String { Localizer.text("Finance", "similarTransactions") }
        public static var probablyBookedAlready: String { Localizer.text("Finance", "probablyBookedAlready") }
        public static var theseRowsMatchABookingAlready: String { Localizer.text("Finance", "theseRowsMatchABookingAlready") }
        public static var reviewImport: String { Localizer.text("Finance", "reviewImport") }
        public static var alreadyBooked: String { Localizer.text("Finance", "alreadyBooked") }
        public static var withoutTheScenarioThePortfolioForecast: String { Localizer.text("Finance", "withoutTheScenarioThePortfolioForecast") }
        public static var refreshReturns: String { Localizer.text("Finance", "refreshReturns") }
        public static var notAnEtf: String { Localizer.text("Finance", "notAnEtf") }
        public static var uploadStatement: String { Localizer.text("Finance", "uploadStatement") }
        public static var twoWaysToTheSameData: String { Localizer.text("Finance", "twoWaysToTheSameData") }
        public static var accountBalance: String { Localizer.text("Finance", "accountBalance") }
        public static var extract: String { Localizer.text("Finance", "extract") }
        public static var countsAs: String { Localizer.text("Finance", "countsAs") }
        public static var addRefund: String { Localizer.text("Finance", "addRefund") }
        public static var linkAsRefund: String { Localizer.text("Finance", "linkAsRefund") }
        public static var originalTransaction: String { Localizer.text("Finance", "originalTransaction") }
        public static var theOriginalTransactionIsMissing: String { Localizer.text("Finance", "theOriginalTransactionIsMissing") }
        public static var removeLink: String { Localizer.text("Finance", "removeLink") }
        public static var refunds: String { Localizer.text("Finance", "refunds") }
        public static var purchasePrice2: String { Localizer.text("Finance", "purchasePrice2") }
        public static var salePrice: String { Localizer.text("Finance", "salePrice") }
        public static var bothTransactions: String { Localizer.text("Finance", "bothTransactions") }
        public static var transactionDetails: String { Localizer.text("Finance", "transactionDetails") }
        public static var senderIban: String { Localizer.text("Finance", "senderIban") }
        public static var recipientIban: String { Localizer.text("Finance", "recipientIban") }
        public static var budgetPool: String { Localizer.text("Finance", "budgetPool") }
        public static var expenseGroup: String { Localizer.text("Finance", "expenseGroup") }
        public static var shopping: String { Localizer.text("Finance", "shopping") }
        public static var incomeForecast2: String { Localizer.text("Finance", "incomeForecast2") }
        public static var thereIsNoExpenseToRefund: String { Localizer.text("Finance", "thereIsNoExpenseToRefund") }
        public static var directAssignment: String { Localizer.text("Finance", "directAssignment") }
        public static var splitBudgetPools: String { Localizer.text("Finance", "splitBudgetPools") }
        public static var addSplit: String { Localizer.text("Finance", "addSplit") }
        public static var titleOrNote: String { Localizer.text("Finance", "titleOrNote") }
        public static var noTransactions: String { Localizer.text("Finance", "noTransactions") }
        public static var addIncomeAnExpenseATransfer: String { Localizer.text("Finance", "addIncomeAnExpenseATransfer") }
        public static var thereAreNoTransactionsInThis2: String { Localizer.text("Finance", "thereAreNoTransactionsInThis2") }
        public static var calendarMonth: String { Localizer.text("Finance", "calendarMonth") }
        public static var sinceLastSalary: String { Localizer.text("Finance", "sinceLastSalary") }
        public static func bookingsOnThisDay(_ v1: Any) -> String { Localizer.format("Finance", "bookingsOnThisDay", v1) }
        public static var theFileCouldNotBeRead: String { Localizer.text("Finance", "theFileCouldNotBeRead") }
        public static var csvColumnsWereNotRecognized: String { Localizer.text("Finance", "csvColumnsWereNotRecognized") }
        public static var thisPdfIsNotABank: String { Localizer.text("Finance", "thisPdfIsNotABank") }
        public static var pdfFilesBelongInTheSeparate: String { Localizer.text("Finance", "pdfFilesBelongInTheSeparate") }
        public static var theCamtXmlIsInvalid: String { Localizer.text("Finance", "theCamtXmlIsInvalid") }
        public static var theSelectedAccountWasNotFound: String { Localizer.text("Finance", "theSelectedAccountWasNotFound") }
        public static var importedTransaction: String { Localizer.text("Finance", "importedTransaction") }
        public static var bookingText: String { Localizer.text("Finance", "bookingText") }
        public static var purpose: String { Localizer.text("Finance", "purpose") }
        public static var reference: String { Localizer.text("Finance", "reference") }
        public static var counterparty: String { Localizer.text("Finance", "counterparty") }
        public static var camtTransaction: String { Localizer.text("Finance", "camtTransaction") }
        public static func booked2(_ v1: Any, _ v2: Any) -> String { Localizer.format("Finance", "booked2", v1, v2) }
        public static var alreadyBooked2: String { Localizer.text("Finance", "alreadyBooked2") }
        public static var notBooked: String { Localizer.text("Finance", "notBooked") }
        public static var theNoticeCouldNotBeRead: String { Localizer.text("Finance", "theNoticeCouldNotBeRead") }
        public static var theSparkasseCheckingAccountIsMissing: String { Localizer.text("Finance", "theSparkasseCheckingAccountIsMissing") }
        public static var theTradeRepublicAccountIsMissing: String { Localizer.text("Finance", "theTradeRepublicAccountIsMissing") }
        public static var lififyIsNotReadyYet: String { Localizer.text("Finance", "lififyIsNotReadyYet") }
        public static var recordBankNotice: String { Localizer.text("Finance", "recordBankNotice") }
        public static var interest: String { Localizer.text("Finance", "interest") }
        public static var dividend2: String { Localizer.text("Finance", "dividend2") }
        public static var refund: String { Localizer.text("Finance", "refund") }
        public static var portfolioBuy: String { Localizer.text("Finance", "portfolioBuy") }
        public static var portfolioSale: String { Localizer.text("Finance", "portfolioSale") }
        public static func dailyBudgetExceededBy(_ v1: Any) -> String { Localizer.format("Finance", "dailyBudgetExceededBy", v1) }
        public static func percentUsed(_ v1: Any, _ v2: Any) -> String { Localizer.format("Finance", "percentUsed", v1, v2) }
        public static var budgetAlert: String { Localizer.text("Finance", "budgetAlert") }
        public static func budgetAlerts(_ v1: Any) -> String { Localizer.format("Finance", "budgetAlerts", v1) }
        public static var months3: String { Localizer.text("Finance", "months3") }
        public static func noticePeriodAhead(_ v1: Any) -> String { Localizer.format("Finance", "noticePeriodAhead", v1) }
        public static func stillWantedCancelByOrThe(_ v1: Any, _ v2: Any) -> String { Localizer.format("Finance", "stillWantedCancelByOrThe", v1, v2) }
        public static var crypto: String { Localizer.text("Finance", "crypto") }
        public static var unlockFinance: String { Localizer.text("Finance", "unlockFinance") }
        public static var changeTheFinanceLock: String { Localizer.text("Finance", "changeTheFinanceLock") }
        public static var atPeriodEnd: String { Localizer.text("Finance", "atPeriodEnd") }
        public static var scenarioAtPeriodEnd: String { Localizer.text("Finance", "scenarioAtPeriodEnd") }
        public static var forecastAtPeriodEnd: String { Localizer.text("Finance", "forecastAtPeriodEnd") }
        public static var interestForecast: String { Localizer.text("Finance", "interestForecast") }
        public static func wantsMoreMoney(_ v1: Any) -> String { Localizer.format("Finance", "wantsMoreMoney", v1) }
        public static func insteadOfStillWorthEveryCent(_ v1: Any, _ v2: Any) -> String { Localizer.format("Finance", "insteadOfStillWorthEveryCent", v1, v2) }
        public static var transferOntoThisAccount: String { Localizer.text("Finance", "transferOntoThisAccount") }
        public static var transferFromThisAccount: String { Localizer.text("Finance", "transferFromThisAccount") }
        public static var doNotBook: String { Localizer.text("Finance", "doNotBook") }
        public static var balanceAlertDebit: String { Localizer.text("Finance", "balanceAlertDebit") }
        public static var balanceAlertCredit: String { Localizer.text("Finance", "balanceAlertCredit") }
        public static var buyExecuted: String { Localizer.text("Finance", "buyExecuted") }
        public static var saleExecuted: String { Localizer.text("Finance", "saleExecuted") }
        public static var savingsPlanExecuted: String { Localizer.text("Finance", "savingsPlanExecuted") }
        public static var dividendReceived: String { Localizer.text("Finance", "dividendReceived") }
        public static var cardPayment: String { Localizer.text("Finance", "cardPayment") }
        public static var orderCancelled: String { Localizer.text("Finance", "orderCancelled") }
        public static var transactionId: String { Localizer.text("Finance", "transactionId") }
        public static var yourReviewIsReady: String { Localizer.text("Finance", "yourReviewIsReady") }
        public static var whereDidTheMoneyGoTwo: String { Localizer.text("Finance", "whereDidTheMoneyGoTwo") }
        public static var priceDifference: String { Localizer.text("Finance", "priceDifference") }
        public static var sincePurchase: String { Localizer.text("Finance", "sincePurchase") }
        public static var noPreviousClose: String { Localizer.text("Finance", "noPreviousClose") }
        public static var etfsAndFunds: String { Localizer.text("Finance", "etfsAndFunds") }
        public static var stocksAndOther: String { Localizer.text("Finance", "stocksAndOther") }
        public static var n10Yrs: String { Localizer.text("Finance", "n10Yrs") }
        public static var n5Yrs: String { Localizer.text("Finance", "n5Yrs") }
        public static var defaultText: String { Localizer.text("Finance", "defaultText") }
        public static var stock: String { Localizer.text("Finance", "stock") }
        public static var derivative: String { Localizer.text("Finance", "derivative") }
        public static var materials: String { Localizer.text("Finance", "materials") }
        public static var industrials: String { Localizer.text("Finance", "industrials") }
        public static var consumerDiscretionary: String { Localizer.text("Finance", "consumerDiscretionary") }
        public static var consumerStaples: String { Localizer.text("Finance", "consumerStaples") }
        public static var healthCare: String { Localizer.text("Finance", "healthCare") }
        public static var financials: String { Localizer.text("Finance", "financials") }
        public static var informationTechnology: String { Localizer.text("Finance", "informationTechnology") }
        public static var communication: String { Localizer.text("Finance", "communication") }
        public static var utilities: String { Localizer.text("Finance", "utilities") }
        public static var realEstate: String { Localizer.text("Finance", "realEstate") }
        public static var typeText2: String { Localizer.text("Finance", "typeText2") }
        public static var quantity2: String { Localizer.text("Finance", "quantity2") }
        public static var event: String { Localizer.text("Finance", "event") }
        public static var thePhoneNumberWasNotAccepted: String { Localizer.text("Finance", "thePhoneNumberWasNotAccepted") }
        public static var thePinWasNotAccepted: String { Localizer.text("Finance", "thePinWasNotAccepted") }
        public static var theSignInWasNotConfirmed: String { Localizer.text("Finance", "theSignInWasNotConfirmed") }
        public static var theSessionHasExpiredConfirmAgain: String { Localizer.text("Finance", "theSessionHasExpiredConfirmAgain") }
        public static var tradeRepublicDidNotStartThe: String { Localizer.text("Finance", "tradeRepublicDidNotStartThe") }
        public static var theConfirmationInTheAppArrived: String { Localizer.text("Finance", "theConfirmationInTheAppArrived") }
        public static var theSignInWasRejected: String { Localizer.text("Finance", "theSignInWasRejected") }
        public static var tooManyAttemptsPleaseWaitA: String { Localizer.text("Finance", "tooManyAttemptsPleaseWaitA") }
        public static var theCodeWasNotAccepted: String { Localizer.text("Finance", "theCodeWasNotAccepted") }
        public static var theTradeRepublicReplyCouldNot: String { Localizer.text("Finance", "theTradeRepublicReplyCouldNot") }
        public static var tradeRepublicCouldNotBeReached: String { Localizer.text("Finance", "tradeRepublicCouldNotBeReached") }
        public static var thereIsMoreThanOneDepot: String { Localizer.text("Finance", "thereIsMoreThanOneDepot") }
        public static var signInToTradeRepublic: String { Localizer.text("Finance", "signInToTradeRepublic") }
        public static var confirmTheSignInInThe: String { Localizer.text("Finance", "confirmTheSignInInThe") }
        public static var codeFromTheAuthenticatorApp: String { Localizer.text("Finance", "codeFromTheAuthenticatorApp") }
        public static var signedInTradeRepublicReturnedNo: String { Localizer.text("Finance", "signedInTradeRepublicReturnedNo") }
        public static var continueWithoutSigningIn: String { Localizer.text("Finance", "continueWithoutSigningIn") }
        public static var sendCode: String { Localizer.text("Finance", "sendCode") }
        public static var phoneNumber: String { Localizer.text("Finance", "phoneNumber") }
        public static var pin: String { Localizer.text("Finance", "pin") }
        public static var theDepotIsBeingUpdatedThis: String { Localizer.text("Finance", "theDepotIsBeingUpdatedThis") }
        public static var saveTheBalance: String { Localizer.text("Finance", "saveTheBalance") }
        public static func cashBalanceOnTradeRepublicOn(_ v1: Any) -> String { Localizer.format("Finance", "cashBalanceOnTradeRepublicOn", v1) }
        public static var copyTheResponse: String { Localizer.text("Finance", "copyTheResponse") }
        public static var tradeRepublicExtract: String { Localizer.text("Finance", "tradeRepublicExtract") }
        public static var saveExtract: String { Localizer.text("Finance", "saveExtract") }
        public static var loadExtract: String { Localizer.text("Finance", "loadExtract") }
        public static var pasteExtract: String { Localizer.text("Finance", "pasteExtract") }
        public static var thereIsNoExtractYetSign: String { Localizer.text("Finance", "thereIsNoExtractYetSign") }
        public static func bytesSaveExtractWritesTheFile(_ v1: Any) -> String { Localizer.format("Finance", "bytesSaveExtractWritesTheFile", v1) }
        public static var thatTextIsNotATrade: String { Localizer.text("Finance", "thatTextIsNotATrade") }
        public static var thatIsALififyBackupNot: String { Localizer.text("Finance", "thatIsALififyBackupNot") }
        public static func bookingsTakenFromTheExtract(_ v1: Any) -> String { Localizer.format("Finance", "bookingsTakenFromTheExtract", v1) }
        public static var afterSigningInTheCompleteTimeline: String { Localizer.text("Finance", "afterSigningInTheCompleteTimeline") }
        public static var copied: String { Localizer.text("Finance", "copied") }
        public static var twoWaysToTheSameData2: String { Localizer.text("Finance", "twoWaysToTheSameData2") }
        public static var optionA: String { Localizer.text("Finance", "optionA") }
        public static var optionB: String { Localizer.text("Finance", "optionB") }
        public static var readThePdfStatement: String { Localizer.text("Finance", "readThePdfStatement") }
        public static var fetchTheLiveDepotAndCurrent: String { Localizer.text("Finance", "fetchTheLiveDepotAndCurrent") }
        public static var pinAsInTheTradeRepublic: String { Localizer.text("Finance", "pinAsInTheTradeRepublic") }
        public static var closedDerivatives: String { Localizer.text("Finance", "closedDerivatives") }
        public static var closedDerivativesInfo: String { Localizer.text("Finance", "closedDerivativesInfo") }
        public static func priceAsOf(_ v1: Any) -> String { Localizer.format("Finance", "priceAsOf", v1) }
        public static func priceAsOfSameDay(_ v1: Any, _ v2: Any) -> String { Localizer.format("Finance", "priceAsOfSameDay", v1, v2) }
        public static func priceAsOfRange(_ v1: Any, _ v2: Any) -> String { Localizer.format("Finance", "priceAsOfRange", v1, v2) }
        public static var priceTimeInfo: String { Localizer.text("Finance", "priceTimeInfo") }
    }
}
