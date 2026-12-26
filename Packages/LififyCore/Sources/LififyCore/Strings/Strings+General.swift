import Foundation

// Generated from the language files; the texts live in Resources/de.lproj/General.strings and
// Resources/en.lproj/General.strings. Each name is the key of one text there.

public extension Strings {
    /// The general texts. A constant is a plain text; a function fills the text's values in order.
    enum General {
        public static var off: String { Localizer.text("General", "off") }
        public static var failed: String { Localizer.text("General", "failed") }
        public static var waiting: String { Localizer.text("General", "waiting") }
        public static func lastTryFailed(_ v1: Any) -> String { Localizer.format("General", "lastTryFailed", v1) }
        public static var waitingForTheFirstBackup: String { Localizer.text("General", "waitingForTheFirstBackup") }
        public static func lastBackup(_ v1: Any) -> String { Localizer.format("General", "lastBackup", v1) }
        public static var entireApp: String { Localizer.text("General", "entireApp") }
        public static var finance: String { Localizer.text("General", "finance") }
        public static var challenges: String { Localizer.text("General", "challenges") }
        public static var health: String { Localizer.text("General", "health") }
        public static var restored: String { Localizer.text("General", "restored") }
        public static var yourDayAtAGlance: String { Localizer.text("General", "yourDayAtAGlance") }
        public static var readyForToday: String { Localizer.text("General", "readyForToday") }
        public static var aQuickLookAtToday: String { Localizer.text("General", "aQuickLookAtToday") }
        public static var thatChallengeNoLongerExists: String { Localizer.text("General", "thatChallengeNoLongerExists") }
        public static func canTBeCheckedOffThis(_ v1: Any) -> String { Localizer.format("General", "canTBeCheckedOffThis", v1) }
        public static func isCheckedOff(_ v1: Any) -> String { Localizer.format("General", "isCheckedOff", v1) }
        public static func wasAlreadyDoneToday(_ v1: Any) -> String { Localizer.format("General", "wasAlreadyDoneToday", v1) }
        public static var theMealNeedsAName: String { Localizer.text("General", "theMealNeedsAName") }
        public static func withKcalIsLogged(_ v1: Any, _ v2: Any) -> String { Localizer.format("General", "withKcalIsLogged", v1, v2) }
        public static func isLogged(_ v1: Any) -> String { Localizer.format("General", "isLogged", v1) }
        public static func yourBudgetIsOverBy(_ v1: Any) -> String { Localizer.format("General", "yourBudgetIsOverBy", v1) }
        public static func youHaveLeft(_ v1: Any) -> String { Localizer.format("General", "youHaveLeft", v1) }
        public static func youHaveLeftWhichIsPer(_ v1: Any, _ v2: Any) -> String { Localizer.format("General", "youHaveLeftWhichIsPer", v1, v2) }
        public static var recoveryNeedsABackupOfThe: String { Localizer.text("General", "recoveryNeedsABackupOfThe") }
        public static var theExportContainsNoTransactions: String { Localizer.text("General", "theExportContainsNoTransactions") }
        public static var selectADestinationAccountFirst: String { Localizer.text("General", "selectADestinationAccountFirst") }
        public static var createdTheSeparateCheckingAccount: String { Localizer.text("General", "createdTheSeparateCheckingAccount") }
        public static var bookedTo: String { Localizer.text("General", "bookedTo") }
        public static var dTransactionsImported: String { Localizer.text("General", "dTransactionsImported") }
        public static var dPortfolioPositionsImported: String { Localizer.text("General", "dPortfolioPositionsImported") }
        public static var transactionsBeforeTheStartOfThe: String { Localizer.text("General", "transactionsBeforeTheStartOfThe") }
        public static var reviewMissingRowsAndSimilarBookings: String { Localizer.text("General", "reviewMissingRowsAndSimilarBookings") }
        public static var theBackupContainsNoMainAccount: String { Localizer.text("General", "theBackupContainsNoMainAccount") }
        public static var total: String { Localizer.text("General", "total") }
        public static var spent: String { Localizer.text("General", "spent") }
        public static var remaining: String { Localizer.text("General", "remaining") }
        public static var expenses: String { Localizer.text("General", "expenses") }
        public static var budget: String { Localizer.text("General", "budget") }
        public static var days: String { Localizer.text("General", "days") }
        public static var weeks: String { Localizer.text("General", "weeks") }
        public static var cancel: String { Localizer.text("General", "cancel") }
        public static var save: String { Localizer.text("General", "save") }
        public static var today: String { Localizer.text("General", "today") }
        public static var calendar: String { Localizer.text("General", "calendar") }
        public static var noEntries: String { Localizer.text("General", "noEntries") }
        public static var events: String { Localizer.text("General", "events") }
        public static var title: String { Localizer.text("General", "title") }
        public static var description: String { Localizer.text("General", "description") }
        public static var allDay: String { Localizer.text("General", "allDay") }
        public static var start: String { Localizer.text("General", "start") }
        public static var sportChallenge: String { Localizer.text("General", "sportChallenge") }
        public static var reward: String { Localizer.text("General", "reward") }
        public static var close: String { Localizer.text("General", "close") }
        public static var save2: String { Localizer.text("General", "save2") }
        public static var none: String { Localizer.text("General", "none") }
        public static var none2: String { Localizer.text("General", "none2") }
        public static var dismiss: String { Localizer.text("General", "dismiss") }
        public static var abstinence: String { Localizer.text("General", "abstinence") }
        public static var challenge: String { Localizer.text("General", "challenge") }
        public static var category: String { Localizer.text("General", "category") }
        public static var group: String { Localizer.text("General", "group") }
        public static var icon: String { Localizer.text("General", "icon") }
        public static var automatic: String { Localizer.text("General", "automatic") }
        public static var newGroup: String { Localizer.text("General", "newGroup") }
        public static var editGroup: String { Localizer.text("General", "editGroup") }
        public static var delete: String { Localizer.text("General", "delete") }
        public static var from: String { Localizer.text("General", "from") }
        public static var sport: String { Localizer.text("General", "sport") }
        public static var more: String { Localizer.text("General", "more") }
        public static var edit: String { Localizer.text("General", "edit") }
        public static var done: String { Localizer.text("General", "done") }
        public static var days2: String { Localizer.text("General", "days2") }
        public static var name: String { Localizer.text("General", "name") }
        public static var openText: String { Localizer.text("General", "openText") }
        public static var accounts: String { Localizer.text("General", "accounts") }
        public static var rewards: String { Localizer.text("General", "rewards") }
        public static var buyFreeze: String { Localizer.text("General", "buyFreeze") }
        public static var locked: String { Localizer.text("General", "locked") }
        public static var daily: String { Localizer.text("General", "daily") }
        public static var home: String { Localizer.text("General", "home") }
        public static var achievements: String { Localizer.text("General", "achievements") }
        public static var settings: String { Localizer.text("General", "settings") }
        public static var training: String { Localizer.text("General", "training") }
        public static var nutrition: String { Localizer.text("General", "nutrition") }
        public static var otherChallenge: String { Localizer.text("General", "otherChallenge") }
        public static var milestone: String { Localizer.text("General", "milestone") }
        public static var otherMilestone: String { Localizer.text("General", "otherMilestone") }
        public static func minutes(_ v1: Any) -> String { Localizer.format("General", "minutes", v1) }
        public static var allAccounts: String { Localizer.text("General", "allAccounts") }
        public static var portfolio: String { Localizer.text("General", "portfolio") }
        public static var userSettings: String { Localizer.text("General", "userSettings") }
        public static var general: String { Localizer.text("General", "general") }
        public static var data: String { Localizer.text("General", "data") }
        public static var time: String { Localizer.text("General", "time") }
        public static var jade: String { Localizer.text("General", "jade") }
        public static var ocean: String { Localizer.text("General", "ocean") }
        public static var bordeaux: String { Localizer.text("General", "bordeaux") }
        public static var amethyst: String { Localizer.text("General", "amethyst") }
        public static var brass: String { Localizer.text("General", "brass") }
        public static var polarLight: String { Localizer.text("General", "polarLight") }
        public static var sunset: String { Localizer.text("General", "sunset") }
        public static var aurora: String { Localizer.text("General", "aurora") }
        public static var financeIsLocked: String { Localizer.text("General", "financeIsLocked") }
        public static var unlock: String { Localizer.text("General", "unlock") }
        public static var info: String { Localizer.text("General", "info") }
        public static var loading: String { Localizer.text("General", "loading") }
        public static var done2: String { Localizer.text("General", "done2") }
        public static var hempLeaf: String { Localizer.text("General", "hempLeaf") }
        public static var cigarette: String { Localizer.text("General", "cigarette") }
        public static var transactions: String { Localizer.text("General", "transactions") }
        public static var income: String { Localizer.text("General", "income") }
        public static var transfer: String { Localizer.text("General", "transfer") }
        public static func stepOf(_ v1: Any, _ v2: Any) -> String { Localizer.format("General", "stepOf", v1, v2) }
        public static var eveningWrapUp: String { Localizer.text("General", "eveningWrapUp") }
        public static var next: String { Localizer.text("General", "next") }
        public static var allOfTodaySChallengesAre: String { Localizer.text("General", "allOfTodaySChallengesAre") }
        public static var noAssignmentIsWaiting: String { Localizer.text("General", "noAssignmentIsWaiting") }
        public static var checkAssignments: String { Localizer.text("General", "checkAssignments") }
        public static var noMealIsLoggedTodayYet: String { Localizer.text("General", "noMealIsLoggedTodayYet") }
        public static var draft: String { Localizer.text("General", "draft") }
        public static var addAMeal: String { Localizer.text("General", "addAMeal") }
        public static var mood: String { Localizer.text("General", "mood") }
        public static var howDidYouFeelTodayFrom: String { Localizer.text("General", "howDidYouFeelTodayFrom") }
        public static var energy: String { Localizer.text("General", "energy") }
        public static var howMuchEnergyDidYouHave: String { Localizer.text("General", "howMuchEnergyDidYouHave") }
        public static var periodReview: String { Localizer.text("General", "periodReview") }
        public static func days3(_ v1: Any) -> String { Localizer.format("General", "days3", v1) }
        public static var reset: String { Localizer.text("General", "reset") }
        public static var perDay: String { Localizer.text("General", "perDay") }
        public static var relapse: String { Localizer.text("General", "relapse") }
        public static var portfolioValue: String { Localizer.text("General", "portfolioValue") }
        public static var continueText: String { Localizer.text("General", "continueText") }
        public static var amount: String { Localizer.text("General", "amount") }
        public static var day: String { Localizer.text("General", "day") }
        public static var target: String { Localizer.text("General", "target") }
        public static var takePhoto: String { Localizer.text("General", "takePhoto") }
        public static var library: String { Localizer.text("General", "library") }
        public static var manual: String { Localizer.text("General", "manual") }
        public static var n7Days: String { Localizer.text("General", "n7Days") }
        public static var n30Days: String { Localizer.text("General", "n30Days") }
        public static var apply: String { Localizer.text("General", "apply") }
        public static var workouts: String { Localizer.text("General", "workouts") }
        public static var welcomeBack: String { Localizer.text("General", "welcomeBack") }
        public static var happyBirthday500CoinsAreIn: String { Localizer.text("General", "happyBirthday500CoinsAreIn") }
        public static var simulatedDay: String { Localizer.text("General", "simulatedDay") }
        public static var eveningWrapUpReady: String { Localizer.text("General", "eveningWrapUpReady") }
        public static var startHere: String { Localizer.text("General", "startHere") }
        public static var period: String { Localizer.text("General", "period") }
        public static var tapToOpenTheCalendar: String { Localizer.text("General", "tapToOpenTheCalendar") }
        public static var notices: String { Localizer.text("General", "notices") }
        public static var closeNotice: String { Localizer.text("General", "closeNotice") }
        public static var checkOffToday: String { Localizer.text("General", "checkOffToday") }
        public static var streakAtRisk: String { Localizer.text("General", "streakAtRisk") }
        public static var youDidIt: String { Localizer.text("General", "youDidIt") }
        public static var thisMonth: String { Localizer.text("General", "thisMonth") }
        public static var thisYear: String { Localizer.text("General", "thisYear") }
        public static var in1Day: String { Localizer.text("General", "in1Day") }
        public static var inText: String { Localizer.text("General", "inText") }
        public static var days4: String { Localizer.text("General", "days4") }
        public static var noTransactionsInThisPeriod: String { Localizer.text("General", "noTransactionsInThisPeriod") }
        public static var showAll: String { Localizer.text("General", "showAll") }
        public static var over: String { Localizer.text("General", "over") }
        public static var left: String { Localizer.text("General", "left") }
        public static var nextSalaryIn1Day: String { Localizer.text("General", "nextSalaryIn1Day") }
        public static var nextSalaryIn: String { Localizer.text("General", "nextSalaryIn") }
        public static var setUpLifify: String { Localizer.text("General", "setUpLifify") }
        public static var howWouldYouLikeToStart: String { Localizer.text("General", "howWouldYouLikeToStart") }
        public static var setUpAsNew: String { Localizer.text("General", "setUpAsNew") }
        public static var restoreAJsonBackupOrParts: String { Localizer.text("General", "restoreAJsonBackupOrParts") }
        public static var theEntireAppOrOnlyOne: String { Localizer.text("General", "theEntireAppOrOnlyOne") }
        public static var welcome: String { Localizer.text("General", "welcome") }
        public static var budgetPeriod: String { Localizer.text("General", "budgetPeriod") }
        public static var mainAccount: String { Localizer.text("General", "mainAccount") }
        public static var importTheMainAccountOptional: String { Localizer.text("General", "importTheMainAccountOptional") }
        public static var addAPortfolioOptional: String { Localizer.text("General", "addAPortfolioOptional") }
        public static var signInToTradeRepublicOptional: String { Localizer.text("General", "signInToTradeRepublicOptional") }
        public static var secondaryIncomeOptional: String { Localizer.text("General", "secondaryIncomeOptional") }
        public static var lifify: String { Localizer.text("General", "lifify") }
        public static var yourName: String { Localizer.text("General", "yourName") }
        public static var dateOfBirth: String { Localizer.text("General", "dateOfBirth") }
        public static var centimetres: String { Localizer.text("General", "centimetres") }
        public static var kilograms: String { Localizer.text("General", "kilograms") }
        public static var sex: String { Localizer.text("General", "sex") }
        public static var goal: String { Localizer.text("General", "goal") }
        public static var theNameIsStoredLocallyOnly: String { Localizer.text("General", "theNameIsStoredLocallyOnly") }
        public static var mainAccountName: String { Localizer.text("General", "mainAccountName") }
        public static var theMainAccountIsRequiredAnd: String { Localizer.text("General", "theMainAccountIsRequiredAnd") }
        public static var selectCsvOrCamt: String { Localizer.text("General", "selectCsvOrCamt") }
        public static var whatIsTheCurrentAccountBalance: String { Localizer.text("General", "whatIsTheCurrentAccountBalance") }
        public static var currentBalance: String { Localizer.text("General", "currentBalance") }
        public static var finishImport: String { Localizer.text("General", "finishImport") }
        public static var transactionsImported: String { Localizer.text("General", "transactionsImported") }
        public static var csvOrCamtOntoTheMain: String { Localizer.text("General", "csvOrCamtOntoTheMain") }
        public static var continueWithoutImport: String { Localizer.text("General", "continueWithoutImport") }
        public static var dTransactionsFoundClosingBalance: String { Localizer.text("General", "dTransactionsFoundClosingBalance") }
        public static var chooseAnotherFile: String { Localizer.text("General", "chooseAnotherFile") }
        public static var firstPeriod: String { Localizer.text("General", "firstPeriod") }
        public static var notSupported: String { Localizer.text("General", "notSupported") }
        public static var tradeRepublicCreatesACheckingAccount: String { Localizer.text("General", "tradeRepublicCreatesACheckingAccount") }
        public static var continueWithoutAPortfolio: String { Localizer.text("General", "continueWithoutAPortfolio") }
        public static var primaryIncome: String { Localizer.text("General", "primaryIncome") }
        public static var positiveTransaction: String { Localizer.text("General", "positiveTransaction") }
        public static var noIban: String { Localizer.text("General", "noIban") }
        public static var name2: String { Localizer.text("General", "name2") }
        public static var forecastAmount: String { Localizer.text("General", "forecastAmount") }
        public static var dueDate: String { Localizer.text("General", "dueDate") }
        public static var calendarDay: String { Localizer.text("General", "calendarDay") }
        public static var addSecondaryIncome: String { Localizer.text("General", "addSecondaryIncome") }
        public static var removeSecondaryIncome: String { Localizer.text("General", "removeSecondaryIncome") }
        public static var finishSetup: String { Localizer.text("General", "finishSetup") }
        public static var firstPeriodOfTheMainAccount: String { Localizer.text("General", "firstPeriodOfTheMainAccount") }
        public static var withoutBookingsOnTheMainAccount: String { Localizer.text("General", "withoutBookingsOnTheMainAccount") }
        public static var back: String { Localizer.text("General", "back") }
        public static var theStatementContainsNoTransactions: String { Localizer.text("General", "theStatementContainsNoTransactions") }
        public static var openingBalance: String { Localizer.text("General", "openingBalance") }
        public static var theMainAccountIsMissingGo: String { Localizer.text("General", "theMainAccountIsMissingGo") }
        public static var theBackupContainsNoMainAccount2: String { Localizer.text("General", "theBackupContainsNoMainAccount2") }
        public static var owedToMe: String { Localizer.text("General", "owedToMe") }
        public static var iOwe: String { Localizer.text("General", "iOwe") }
        public static var createACheckingAccountFirst: String { Localizer.text("General", "createACheckingAccountFirst") }
        public static var account: String { Localizer.text("General", "account") }
        public static var active: String { Localizer.text("General", "active") }
        public static var select: String { Localizer.text("General", "select") }
        public static var savingsGroup: String { Localizer.text("General", "savingsGroup") }
        public static func folder(_ v1: Any) -> String { Localizer.format("General", "folder", v1) }
        public static var chooseFolder: String { Localizer.text("General", "chooseFolder") }
        public static var backUpNow: String { Localizer.text("General", "backUpNow") }
        public static var turnOff: String { Localizer.text("General", "turnOff") }
        public static var folder2: String { Localizer.text("General", "folder2") }
        public static var onceAWeekWhenTheApp: String { Localizer.text("General", "onceAWeekWhenTheApp") }
        public static var automaticBackup: String { Localizer.text("General", "automaticBackup") }
        public static var backupSaved: String { Localizer.text("General", "backupSaved") }
        public static var exportEntireApp: String { Localizer.text("General", "exportEntireApp") }
        public static var exportFinance: String { Localizer.text("General", "exportFinance") }
        public static var exportChallenges: String { Localizer.text("General", "exportChallenges") }
        public static var exportHealth: String { Localizer.text("General", "exportHealth") }
        public static var restoreBackup: String { Localizer.text("General", "restoreBackup") }
        public static var backup: String { Localizer.text("General", "backup") }
        public static var exportCreatesAJsonFileYou: String { Localizer.text("General", "exportCreatesAJsonFileYou") }
        public static var deleteFinance: String { Localizer.text("General", "deleteFinance") }
        public static var deleteHealth: String { Localizer.text("General", "deleteHealth") }
        public static var deleteChallenges: String { Localizer.text("General", "deleteChallenges") }
        public static var deleteAllData: String { Localizer.text("General", "deleteAllData") }
        public static var resetApp: String { Localizer.text("General", "resetApp") }
        public static var deleteRemovesAnAreaSData: String { Localizer.text("General", "deleteRemovesAnAreaSData") }
        public static var deletePermanently: String { Localizer.text("General", "deletePermanently") }
        public static var resetFailed: String { Localizer.text("General", "resetFailed") }
        public static var destinationAccount: String { Localizer.text("General", "destinationAccount") }
        public static var newSeparateCheckingAccount: String { Localizer.text("General", "newSeparateCheckingAccount") }
        public static var importCsvOrCamt: String { Localizer.text("General", "importCsvOrCamt") }
        public static var whatIsTheCurrentBalanceOn: String { Localizer.text("General", "whatIsTheCurrentBalanceOn") }
        public static var bankImport: String { Localizer.text("General", "bankImport") }
        public static var downloadYourTransactionsFromOnlineBanking: String { Localizer.text("General", "downloadYourTransactionsFromOnlineBanking") }
        public static var deleteFinance2: String { Localizer.text("General", "deleteFinance2") }
        public static var deleteHealth2: String { Localizer.text("General", "deleteHealth2") }
        public static var deleteChallenges2: String { Localizer.text("General", "deleteChallenges2") }
        public static var deleteAllData2: String { Localizer.text("General", "deleteAllData2") }
        public static var resetTheEntireApp: String { Localizer.text("General", "resetTheEntireApp") }
        public static var transactionsBudgetsForecastsShoppingDebtsHoldings: String { Localizer.text("General", "transactionsBudgetsForecastsShoppingDebtsHoldings") }
        public static var workoutPlansSessionsMealsWithPhotos: String { Localizer.text("General", "workoutPlansSessionsMealsWithPhotos") }
        public static var challengesCalendarShopCoinsAndThe: String { Localizer.text("General", "challengesCalendarShopCoinsAndThe") }
        public static var transactionsBudgetsChallengesAndOtherContent: String { Localizer.text("General", "transactionsBudgetsChallengesAndOtherContent") }
        public static var accountsWorkoutDataAndSettingsWill: String { Localizer.text("General", "accountsWorkoutDataAndSettingsWill") }
        public static var emergencyFund: String { Localizer.text("General", "emergencyFund") }
        public static var eveningWrapUp2: String { Localizer.text("General", "eveningWrapUp2") }
        public static var aShortFlowInTheEvening: String { Localizer.text("General", "aShortFlowInTheEvening") }
        public static var etfData: String { Localizer.text("General", "etfData") }
        public static func noClearLinkYetEachSide(_ v1: Any) -> String { Localizer.format("General", "noClearLinkYetEachSide", v1) }
        public static var insights: String { Localizer.text("General", "insights") }
        public static func lififyComparesDaysWithAndWithout(_ v1: Any, _ v2: Any) -> String { Localizer.format("General", "lififyComparesDaysWithAndWithout", v1, v2) }
        public static var returnScenario: String { Localizer.text("General", "returnScenario") }
        public static var developerMode: String { Localizer.text("General", "developerMode") }
        public static var moreSettings: String { Localizer.text("General", "moreSettings") }
        public static var language: String { Localizer.text("General", "language") }
        public static var appearance: String { Localizer.text("General", "appearance") }
        public static var style: String { Localizer.text("General", "style") }
        public static var random: String { Localizer.text("General", "random") }
        public static var appearance2: String { Localizer.text("General", "appearance2") }
        public static var languageSwitchesEveryTextOfThe: String { Localizer.text("General", "languageSwitchesEveryTextOfThe") }
        public static var notifications: String { Localizer.text("General", "notifications") }
        public static var version: String { Localizer.text("General", "version") }
        public static var app: String { Localizer.text("General", "app") }
        public static var forTryingThingsOutLififyActs: String { Localizer.text("General", "forTryingThingsOutLififyActs") }
        public static var currentDay: String { Localizer.text("General", "currentDay") }
        public static var thisDayAppliesToHomeChallenges: String { Localizer.text("General", "thisDayAppliesToHomeChallenges") }
        public static var clearWallet: String { Localizer.text("General", "clearWallet") }
        public static var development: String { Localizer.text("General", "development") }
        public static var clearTheWallet: String { Localizer.text("General", "clearTheWallet") }
        public static var deleteHistoryAndSetTo0: String { Localizer.text("General", "deleteHistoryAndSetTo0") }
        public static var allCoinBookingsAreDeletedFor: String { Localizer.text("General", "allCoinBookingsAreDeletedFor") }
        public static var dailyBriefing: String { Localizer.text("General", "dailyBriefing") }
        public static var morningBriefing: String { Localizer.text("General", "morningBriefing") }
        public static var oneNoticeADayWithWhat: String { Localizer.text("General", "oneNoticeADayWithWhat") }
        public static var bankImportAndTradeRepublic: String { Localizer.text("General", "bankImportAndTradeRepublic") }
        public static var shortcutsAndNotices: String { Localizer.text("General", "shortcutsAndNotices") }
        public static var budgetAndAlerts: String { Localizer.text("General", "budgetAndAlerts") }
        public static var bankImport2: String { Localizer.text("General", "bankImport2") }
        public static var on: String { Localizer.text("General", "on") }
        public static var dataAndForecast: String { Localizer.text("General", "dataAndForecast") }
        public static var feePerBooking: String { Localizer.text("General", "feePerBooking") }
        public static var suggestedAsTheFeeForEvery: String { Localizer.text("General", "suggestedAsTheFeeForEvery") }
        public static var planDividends: String { Localizer.text("General", "planDividends") }
        public static var theExpectedPayoutsOfYourPositions: String { Localizer.text("General", "theExpectedPayoutsOfYourPositions") }
        public static var planInterest: String { Localizer.text("General", "planInterest") }
        public static var theForecastAddsInterestOnThe: String { Localizer.text("General", "theForecastAddsInterestOnThe") }
        public static var yearlyRate: String { Localizer.text("General", "yearlyRate") }
        public static var feesAndPlanning: String { Localizer.text("General", "feesAndPlanning") }
        public static var eachPortfolioIsLinkedToOne: String { Localizer.text("General", "eachPortfolioIsLinkedToOne") }
        public static var whenAPeriodEndsSalaryPeriod: String { Localizer.text("General", "whenAPeriodEndsSalaryPeriod") }
        public static var review: String { Localizer.text("General", "review") }
        public static var separate: String { Localizer.text("General", "separate") }
        public static var addCategory: String { Localizer.text("General", "addCategory") }
        public static var categories: String { Localizer.text("General", "categories") }
        public static var sportAbstinenceAndOtherAlwaysExist: String { Localizer.text("General", "sportAbstinenceAndOtherAlwaysExist") }
        public static var calendarReminders: String { Localizer.text("General", "calendarReminders") }
        public static var factor: String { Localizer.text("General", "factor") }
        public static var streakFreeze: String { Localizer.text("General", "streakFreeze") }
        public static var aFreezeSavesAStreakAcross: String { Localizer.text("General", "aFreezeSavesAStreakAcross") }
        public static var streakMultiplier: String { Localizer.text("General", "streakMultiplier") }
        public static var fromAStreakLengthOn3: String { Localizer.text("General", "fromAStreakLengthOn3") }
        public static var milestoneBonus: String { Localizer.text("General", "milestoneBonus") }
        public static var eachMilestoneStepReachedPaysXp: String { Localizer.text("General", "eachMilestoneStepReachedPaysXp") }
        public static var after: String { Localizer.text("General", "after") }
        public static var chime: String { Localizer.text("General", "chime") }
        public static var weightStep: String { Localizer.text("General", "weightStep") }
        public static var theChimePlaysWhenTheRest: String { Localizer.text("General", "theChimePlaysWhenTheRest") }
        public static var chooseAccountSparkasseInTheShortcut: String { Localizer.text("General", "chooseAccountSparkasseInTheShortcut") }
        public static var chooseAccountTradeRepublicInThe: String { Localizer.text("General", "chooseAccountTradeRepublicInThe") }
        public static var theShortcutsAppKnowsTheAccounts: String { Localizer.text("General", "theShortcutsAppKnowsTheAccounts") }
        public static var bankNotices: String { Localizer.text("General", "bankNotices") }
        public static var inTheShortcutsAppUnderAutomation: String { Localizer.text("General", "inTheShortcutsAppUnderAutomation") }
        public static var automationEmailInTheShortcutsApp: String { Localizer.text("General", "automationEmailInTheShortcutsApp") }
        public static var setup: String { Localizer.text("General", "setup") }
        public static var noTemplateYet: String { Localizer.text("General", "noTemplateYet") }
        public static var addTemplate: String { Localizer.text("General", "addTemplate") }
        public static var shortcuts: String { Localizer.text("General", "shortcuts") }
        public static var booking: String { Localizer.text("General", "booking") }
        public static var otherAccount: String { Localizer.text("General", "otherAccount") }
        public static var whatToRun: String { Localizer.text("General", "whatToRun") }
        public static var whatTheNoticeLooksLike: String { Localizer.text("General", "whatTheNoticeLooksLike") }
        public static var anExampleBankNoticeTheSame: String { Localizer.text("General", "anExampleBankNoticeTheSame") }
        public static var template: String { Localizer.text("General", "template") }
        public static var thisNoticeIsNotBooked: String { Localizer.text("General", "thisNoticeIsNotBooked") }
        public static var theExampleDoesNotYetHave: String { Localizer.text("General", "theExampleDoesNotYetHave") }
        public static func example(_ v1: Any, _ v2: Any, _ v3: Any) -> String { Localizer.format("General", "example", v1, v2, v3) }
        public static var defaultList: String { Localizer.text("General", "defaultList") }
        public static var onceAccessIsAllowedLififySyncs: String { Localizer.text("General", "onceAccessIsAllowedLififySyncs") }
        public static var syncNow: String { Localizer.text("General", "syncNow") }
        public static var systemIntegration: String { Localizer.text("General", "systemIntegration") }
        public static var listForChallenges: String { Localizer.text("General", "listForChallenges") }
        public static var reminders: String { Localizer.text("General", "reminders") }
        public static var lififyAddsNewChallengesToThis: String { Localizer.text("General", "lififyAddsNewChallengesToThis") }
        public static var importedEvents: String { Localizer.text("General", "importedEvents") }
        public static var importedReminders: String { Localizer.text("General", "importedReminders") }
        public static var calendarSync: String { Localizer.text("General", "calendarSync") }
        public static var sync: String { Localizer.text("General", "sync") }
        public static var statistics: String { Localizer.text("General", "statistics") }
        public static var personal: String { Localizer.text("General", "personal") }
        public static var yourDateOfBirthGivesYour: String { Localizer.text("General", "yourDateOfBirthGivesYour") }
        public static var body: String { Localizer.text("General", "body") }
        public static var fromHeightWeightAgeAndSex: String { Localizer.text("General", "fromHeightWeightAgeAndSex") }
        public static var profile: String { Localizer.text("General", "profile") }
        public static var removePhoto: String { Localizer.text("General", "removePhoto") }
        public static var longestStreak: String { Localizer.text("General", "longestStreak") }
        public static var checkOffs: String { Localizer.text("General", "checkOffs") }
        public static var memberSince: String { Localizer.text("General", "memberSince") }
        public static var dataStoreUnavailable: String { Localizer.text("General", "dataStoreUnavailable") }
        public static var yourDataWasNotChangedYou: String { Localizer.text("General", "yourDataWasNotChangedYou") }
        public static var restoreFailed: String { Localizer.text("General", "restoreFailed") }
        public static var expense: String { Localizer.text("General", "expense") }
        public static var other: String { Localizer.text("General", "other") }
        public static var debitedOnThe2nd9th16th: String { Localizer.text("General", "debitedOnThe2nd9th16th") }
        public static var debitedOnThe2ndAnd16th: String { Localizer.text("General", "debitedOnThe2ndAnd16th") }
        public static var debitedOnThe2ndIfThat: String { Localizer.text("General", "debitedOnThe2ndIfThat") }
        public static var debitedOnceAYearOnThe: String { Localizer.text("General", "debitedOnceAYearOnThe") }
        public static var week: String { Localizer.text("General", "week") }
        public static var month: String { Localizer.text("General", "month") }
        public static var once: String { Localizer.text("General", "once") }
        public static var irregular: String { Localizer.text("General", "irregular") }
        public static var weekly: String { Localizer.text("General", "weekly") }
        public static var monthly: String { Localizer.text("General", "monthly") }
        public static var yearly: String { Localizer.text("General", "yearly") }
        public static var habit: String { Localizer.text("General", "habit") }
        public static var toDo: String { Localizer.text("General", "toDo") }
        public static var noImportedRecommendations: String { Localizer.text("General", "noImportedRecommendations") }
        public static var recommendations: String { Localizer.text("General", "recommendations") }
        public static var nothingIsScheduledToday: String { Localizer.text("General", "nothingIsScheduledToday") }
        public static var monday: String { Localizer.text("General", "monday") }
        public static var tuesday: String { Localizer.text("General", "tuesday") }
        public static var wednesday: String { Localizer.text("General", "wednesday") }
        public static var thursday: String { Localizer.text("General", "thursday") }
        public static var friday: String { Localizer.text("General", "friday") }
        public static var saturday: String { Localizer.text("General", "saturday") }
        public static var sunday: String { Localizer.text("General", "sunday") }
        public static var mo: String { Localizer.text("General", "mo") }
        public static var tu: String { Localizer.text("General", "tu") }
        public static var we: String { Localizer.text("General", "we") }
        public static var th: String { Localizer.text("General", "th") }
        public static var fr: String { Localizer.text("General", "fr") }
        public static var sa: String { Localizer.text("General", "sa") }
        public static var su: String { Localizer.text("General", "su") }
        public static var callingItADay: String { Localizer.text("General", "callingItADay") }
        public static var twoMinutesCheckOffConfirmAssignments: String { Localizer.text("General", "twoMinutesCheckOffConfirmAssignments") }
        public static var checking: String { Localizer.text("General", "checking") }
        public static var savingsPot: String { Localizer.text("General", "savingsPot") }
        public static var balanceAdjustment: String { Localizer.text("General", "balanceAdjustment") }
        public static var biweekly: String { Localizer.text("General", "biweekly") }
        public static var firstBankingDay: String { Localizer.text("General", "firstBankingDay") }
        public static var lastBankingDay: String { Localizer.text("General", "lastBankingDay") }
        public static var salaryPeriod: String { Localizer.text("General", "salaryPeriod") }
        public static var calendarYear: String { Localizer.text("General", "calendarYear") }
        public static var system: String { Localizer.text("General", "system") }
        public static var light: String { Localizer.text("General", "light") }
        public static var dark: String { Localizer.text("General", "dark") }
        public static func onTrainingDaysYouSpendPercent(_ v1: Any) -> String { Localizer.format("General", "onTrainingDaysYouSpendPercent", v1) }
        public static func onTrainingDaysYouSpendPercent2(_ v1: Any) -> String { Localizer.format("General", "onTrainingDaysYouSpendPercent2", v1) }
        public static func afterDaysUnderStepsYouEat(_ v1: Any, _ v2: Any, _ v3: Any) -> String { Localizer.format("General", "afterDaysUnderStepsYouEat", v1, v2, v3) }
        public static var onTrainingDaysYouRateYour: String { Localizer.text("General", "onTrainingDaysYouRateYour") }
        public static var onTrainingDaysYouRateYour2: String { Localizer.text("General", "onTrainingDaysYouRateYour2") }
        public static var onTrainingDaysYouRateYour3: String { Localizer.text("General", "onTrainingDaysYouRateYour3") }
        public static var onTrainingDaysYouRateYour4: String { Localizer.text("General", "onTrainingDaysYouRateYour4") }
        public static func linkedToChallenge(_ v1: Any) -> String { Localizer.format("General", "linkedToChallenge", v1) }
        public static func linkedToGroup(_ v1: Any) -> String { Localizer.format("General", "linkedToGroup", v1) }
        public static func linkedToReward(_ v1: Any) -> String { Localizer.format("General", "linkedToReward", v1) }
        public static func linkedToChallenges(_ v1: Any) -> String { Localizer.format("General", "linkedToChallenges", v1) }
        public static func linkedToCalendar(_ v1: Any, _ v2: Any) -> String { Localizer.format("General", "linkedToCalendar", v1, v2) }
        public static func linkedToCalendar2(_ v1: Any) -> String { Localizer.format("General", "linkedToCalendar2", v1) }
        public static func copy(_ v1: Any) -> String { Localizer.format("General", "copy", v1) }
        public static var controlStartTraining: String { Localizer.text("General", "controlStartTraining") }
        public static var controlLogMeal: String { Localizer.text("General", "controlLogMeal") }
        public static var controlMeal: String { Localizer.text("General", "controlMeal") }
        public static var controlRemainingBudget: String { Localizer.text("General", "controlRemainingBudget") }
        public static var tradeRepublicRecognized: String { Localizer.text("General", "tradeRepublicRecognized") }
        public static func tradeRepublicImportPrompt(_ v1: Any) -> String { Localizer.format("General", "tradeRepublicImportPrompt", v1) }
        public static var importTheStatement: String { Localizer.text("General", "importTheStatement") }
        public static func sparkasseImportPrompt(_ v1: Any) -> String { Localizer.format("General", "sparkasseImportPrompt", v1) }
        public static var askToImportAfterNotices: String { Localizer.text("General", "askToImportAfterNotices") }
        public static var askToImportAfterNoticesInfo: String { Localizer.text("General", "askToImportAfterNoticesInfo") }
        public static var importReminders: String { Localizer.text("General", "importReminders") }
        public static var homeOverview: String { Localizer.text("General", "homeOverview") }
        public static var homeStartView: String { Localizer.text("General", "homeStartView") }
        public static var homeStartViewInfo: String { Localizer.text("General", "homeStartViewInfo") }
        public static var noticeLimits: String { Localizer.text("General", "noticeLimits") }
        public static var noticeLimitsInfo: String { Localizer.text("General", "noticeLimitsInfo") }
        public static var quietHoursFrom: String { Localizer.text("General", "quietHoursFrom") }
        public static var quietHoursFromInfo: String { Localizer.text("General", "quietHoursFromInfo") }
        public static var quietHoursUntil: String { Localizer.text("General", "quietHoursUntil") }
        public static var quietHoursUntilInfo: String { Localizer.text("General", "quietHoursUntilInfo") }
        public static var noticesPerHour: String { Localizer.text("General", "noticesPerHour") }
        public static var noticesPerHourInfo: String { Localizer.text("General", "noticesPerHourInfo") }
        public static var ultronAboutBookings: String { Localizer.text("General", "ultronAboutBookings") }
        public static var ultronAboutBudgets: String { Localizer.text("General", "ultronAboutBudgets") }
        public static var ultronAboutFixedCosts: String { Localizer.text("General", "ultronAboutFixedCosts") }
        public static var ultronAboutExpectedIncome: String { Localizer.text("General", "ultronAboutExpectedIncome") }
        public static var ultronAboutAccounts: String { Localizer.text("General", "ultronAboutAccounts") }
        public static var ultronAboutPortfolio: String { Localizer.text("General", "ultronAboutPortfolio") }
        public static var ultronAboutShopping: String { Localizer.text("General", "ultronAboutShopping") }
        public static var ultronAboutDebts: String { Localizer.text("General", "ultronAboutDebts") }
        public static var ultronAboutSharedExpenses: String { Localizer.text("General", "ultronAboutSharedExpenses") }
        public static var ultronAboutChallenges: String { Localizer.text("General", "ultronAboutChallenges") }
        public static var ultronAboutChallengeHistory: String { Localizer.text("General", "ultronAboutChallengeHistory") }
        public static var ultronAboutCoins: String { Localizer.text("General", "ultronAboutCoins") }
        public static var ultronAboutWorkouts: String { Localizer.text("General", "ultronAboutWorkouts") }
        public static var ultronAboutMeals: String { Localizer.text("General", "ultronAboutMeals") }
        public static var ultronAboutSteps: String { Localizer.text("General", "ultronAboutSteps") }
        public static var ultronAboutAbstinence: String { Localizer.text("General", "ultronAboutAbstinence") }
        public static var ultronAboutMood: String { Localizer.text("General", "ultronAboutMood") }
        public static var ultronAboutBody: String { Localizer.text("General", "ultronAboutBody") }
        public static var ultronAbstinenceTitle: String { Localizer.text("General", "ultronAbstinenceTitle") }
        public static var ultronActionAddBooking: String { Localizer.text("General", "ultronActionAddBooking") }
        public static var ultronActionChangeBooking: String { Localizer.text("General", "ultronActionChangeBooking") }
        public static var ultronActionDeleteBooking: String { Localizer.text("General", "ultronActionDeleteBooking") }
        public static var ultronActionAddChallenge: String { Localizer.text("General", "ultronActionAddChallenge") }
        public static var ultronActionCheckChallenge: String { Localizer.text("General", "ultronActionCheckChallenge") }
        public static var ultronActionAddShopping: String { Localizer.text("General", "ultronActionAddShopping") }
        public static var ultronActionMarkShopping: String { Localizer.text("General", "ultronActionMarkShopping") }
        public static var ultronActionAddDebt: String { Localizer.text("General", "ultronActionAddDebt") }
        public static var ultronActionSettleDebt: String { Localizer.text("General", "ultronActionSettleDebt") }
        public static var ultronLabelKind: String { Localizer.text("General", "ultronLabelKind") }
        public static var ultronLabelTitle: String { Localizer.text("General", "ultronLabelTitle") }
        public static var ultronLabelAmount: String { Localizer.text("General", "ultronLabelAmount") }
        public static var ultronLabelDate: String { Localizer.text("General", "ultronLabelDate") }
        public static var ultronLabelAccount: String { Localizer.text("General", "ultronLabelAccount") }
        public static var ultronLabelToAccount: String { Localizer.text("General", "ultronLabelToAccount") }
        public static var ultronLabelBudget: String { Localizer.text("General", "ultronLabelBudget") }
        public static var ultronLabelId: String { Localizer.text("General", "ultronLabelId") }
        public static var ultronLabelCategory: String { Localizer.text("General", "ultronLabelCategory") }
        public static var ultronLabelRecurrence: String { Localizer.text("General", "ultronLabelRecurrence") }
        public static var ultronLabelWeekdays: String { Localizer.text("General", "ultronLabelWeekdays") }
        public static var ultronLabelCoins: String { Localizer.text("General", "ultronLabelCoins") }
        public static var ultronLabelPrice: String { Localizer.text("General", "ultronLabelPrice") }
        public static var ultronLabelGroup: String { Localizer.text("General", "ultronLabelGroup") }
        public static var ultronLabelBought: String { Localizer.text("General", "ultronLabelBought") }
        public static var ultronLabelPerson: String { Localizer.text("General", "ultronLabelPerson") }
        public static var ultronLabelDirection: String { Localizer.text("General", "ultronLabelDirection") }
        public static var ultronLabelSettled: String { Localizer.text("General", "ultronLabelSettled") }
        public static var ultronAboutPositive: String { Localizer.text("General", "ultronAboutPositive") }
        public static var ultronAboutDefaultToday: String { Localizer.text("General", "ultronAboutDefaultToday") }
        public static var ultronAboutDefaultMainAccount: String { Localizer.text("General", "ultronAboutDefaultMainAccount") }
        public static var ultronAboutOnlyTransfer: String { Localizer.text("General", "ultronAboutOnlyTransfer") }
        public static var ultronAboutOnlyExpense: String { Localizer.text("General", "ultronAboutOnlyExpense") }
        public static var ultronAboutWeekdayNumbers: String { Localizer.text("General", "ultronAboutWeekdayNumbers") }
        public static var ultronAboutOwedToMe: String { Localizer.text("General", "ultronAboutOwedToMe") }
        public static var ultronAboutPersonName: String { Localizer.text("General", "ultronAboutPersonName") }
        public static func ultronDoneBookingAdded(_ v1: Any, _ v2: Any) -> String { Localizer.format("General", "ultronDoneBookingAdded", v1, v2) }
        public static func ultronDoneBookingChanged(_ v1: Any) -> String { Localizer.format("General", "ultronDoneBookingChanged", v1) }
        public static func ultronDoneBookingDeleted(_ v1: Any) -> String { Localizer.format("General", "ultronDoneBookingDeleted", v1) }
        public static func ultronDoneChallengeAdded(_ v1: Any) -> String { Localizer.format("General", "ultronDoneChallengeAdded", v1) }
        public static func ultronDoneChallengeChecked(_ v1: Any) -> String { Localizer.format("General", "ultronDoneChallengeChecked", v1) }
        public static func ultronDoneChallengeAlreadyChecked(_ v1: Any) -> String { Localizer.format("General", "ultronDoneChallengeAlreadyChecked", v1) }
        public static func ultronDoneShoppingAdded(_ v1: Any) -> String { Localizer.format("General", "ultronDoneShoppingAdded", v1) }
        public static func ultronDoneShoppingMarked(_ v1: Any) -> String { Localizer.format("General", "ultronDoneShoppingMarked", v1) }
        public static func ultronDoneShoppingUnmarked(_ v1: Any) -> String { Localizer.format("General", "ultronDoneShoppingUnmarked", v1) }
        public static func ultronDoneDebtAdded(_ v1: Any, _ v2: Any) -> String { Localizer.format("General", "ultronDoneDebtAdded", v1, v2) }
        public static func ultronDoneDebtSettled(_ v1: Any) -> String { Localizer.format("General", "ultronDoneDebtSettled", v1) }
        public static func ultronDoneDebtReopened(_ v1: Any) -> String { Localizer.format("General", "ultronDoneDebtReopened", v1) }
        public static var ultronRefusedNotAllowed: String { Localizer.text("General", "ultronRefusedNotAllowed") }
        public static var ultronRefusedTooOld: String { Localizer.text("General", "ultronRefusedTooOld") }
        public static var ultronRefusedUnknownAction: String { Localizer.text("General", "ultronRefusedUnknownAction") }
        public static func ultronRefusedMissing(_ v1: Any) -> String { Localizer.format("General", "ultronRefusedMissing", v1) }
        public static func ultronRefusedInvalid(_ v1: Any) -> String { Localizer.format("General", "ultronRefusedInvalid", v1) }
        public static var ultronRefusedNotFound: String { Localizer.text("General", "ultronRefusedNotFound") }
        public static var ultronRefusedNoAccount: String { Localizer.text("General", "ultronRefusedNoAccount") }
        public static var ultronRefusedCannotCheck: String { Localizer.text("General", "ultronRefusedCannotCheck") }
        public static func ultronRefusedBooking(_ v1: Any) -> String { Localizer.format("General", "ultronRefusedBooking", v1) }
        public static var ultronRefusedFailed: String { Localizer.text("General", "ultronRefusedFailed") }
        public static var ultronNoticeTitle: String { Localizer.text("General", "ultronNoticeTitle") }
        public static var ultronSettingsTitle: String { Localizer.text("General", "ultronSettingsTitle") }
        public static var ultronCode: String { Localizer.text("General", "ultronCode") }
        public static var ultronCodeInvalid: String { Localizer.text("General", "ultronCodeInvalid") }
        public static var ultronCodeInfo: String { Localizer.text("General", "ultronCodeInfo") }
        public static var ultronFolderInfo: String { Localizer.text("General", "ultronFolderInfo") }
        public static var ultronAreas: String { Localizer.text("General", "ultronAreas") }
        public static var ultronAreasInfo: String { Localizer.text("General", "ultronAreasInfo") }
        public static var ultronAreaBookings: String { Localizer.text("General", "ultronAreaBookings") }
        public static var ultronAreaBudgets: String { Localizer.text("General", "ultronAreaBudgets") }
        public static var ultronAreaFixedCosts: String { Localizer.text("General", "ultronAreaFixedCosts") }
        public static var ultronAreaExpectedIncome: String { Localizer.text("General", "ultronAreaExpectedIncome") }
        public static var ultronAreaAccounts: String { Localizer.text("General", "ultronAreaAccounts") }
        public static var ultronAreaPortfolio: String { Localizer.text("General", "ultronAreaPortfolio") }
        public static var ultronAreaShopping: String { Localizer.text("General", "ultronAreaShopping") }
        public static var ultronAreaDebts: String { Localizer.text("General", "ultronAreaDebts") }
        public static var ultronAreaSharedExpenses: String { Localizer.text("General", "ultronAreaSharedExpenses") }
        public static var ultronAreaChallenges: String { Localizer.text("General", "ultronAreaChallenges") }
        public static var ultronAreaChallengeHistory: String { Localizer.text("General", "ultronAreaChallengeHistory") }
        public static var ultronAreaCoins: String { Localizer.text("General", "ultronAreaCoins") }
        public static var ultronAreaWorkouts: String { Localizer.text("General", "ultronAreaWorkouts") }
        public static var ultronAreaMeals: String { Localizer.text("General", "ultronAreaMeals") }
        public static var ultronAreaSteps: String { Localizer.text("General", "ultronAreaSteps") }
        public static var ultronAreaAbstinence: String { Localizer.text("General", "ultronAreaAbstinence") }
        public static var ultronAreaMood: String { Localizer.text("General", "ultronAreaMood") }
        public static var ultronAreaBody: String { Localizer.text("General", "ultronAreaBody") }
        public static var ultronAllowsWriting: String { Localizer.text("General", "ultronAllowsWriting") }
        public static var ultronAllowsWritingInfo: String { Localizer.text("General", "ultronAllowsWritingInfo") }
        public static var ultronStatus: String { Localizer.text("General", "ultronStatus") }
        public static var ultronStatusInfo: String { Localizer.text("General", "ultronStatusInfo") }
        public static func ultronLastWritten(_ v1: Any) -> String { Localizer.format("General", "ultronLastWritten", v1) }
        public static var ultronNeverWritten: String { Localizer.text("General", "ultronNeverWritten") }
        public static func ultronLastError(_ v1: Any) -> String { Localizer.format("General", "ultronLastError", v1) }
        public static func ultronUnreadable(_ v1: Any) -> String { Localizer.format("General", "ultronUnreadable", v1) }
        public static var ultronDisconnect: String { Localizer.text("General", "ultronDisconnect") }
        public static var ultronDisconnectQuestion: String { Localizer.text("General", "ultronDisconnectQuestion") }
        public static var ultronDisconnectMessage: String { Localizer.text("General", "ultronDisconnectMessage") }
        public static var yummaiKey: String { Localizer.text("General", "yummaiKey") }
        public static var yummaiKeyStored: String { Localizer.text("General", "yummaiKeyStored") }
        public static var yummaiKeyInfo: String { Localizer.text("General", "yummaiKeyInfo") }
    }
}
