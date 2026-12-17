import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// A backup file for the system's file exporter.
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data = Data()) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

/// The parts of the app a backup can hold.
enum BackupScope: String, CaseIterable {
    case all
    case finance
    case challenges
    case training

    static let restoreOrder: [BackupScope] = [.all, .finance, .challenges, .training]
    static let allowsSeveralFiles = true

    var exportFilenamePrefix: String {
        switch self {
        case .all: "Lifify"
        case .finance: "Lifify-Finanzen"
        case .challenges: "Lifify-Challenges"
        case .training: "Lifify-Gesundheit"
        }
    }

    var restoreName: String {
        switch self {
        case .all: Strings.General.entireApp
        case .finance: Strings.General.finance
        case .challenges: Strings.General.challenges
        case .training: Strings.General.health
        }
    }
}

/// Exports, restores, and deletes user data.
@MainActor
enum BackupService {
    /// The meal list of a Health backup. Photos are not part of any backup.
    private static let mealLogType = "mealLog"
    /// The favorite meals of a full or Health backup.
    private static let mealFavoritesType = "mealFavorites"
    /// The weekly meal plan of a full or Health backup.
    private static let mealPlanType = "mealPlan"
    /// The mood and energy ratings of a full or Health backup.
    private static let dayRatingsType = "dayRatings"
    private static let financeTypes: Set<String> = [
        "account", "entry", "split", "fixed", "variable", "pool", "forecast", "shopping", "debt",
        "group", "line", "holding", "holdingLot", "savingsPlan", "closedPosition", "portfolioLink",
        "marketSymbol", "previousClose", "purchaseDate",
        "primaryIncome", "secondaryIncome", "incomeAssignment", "expenseGroupAssignment",
        LinkTable.backupType, TransferForecastStore.backupType, NoticeTemplateStore.backupType,
        ContractTermsStore.backupType
    ]
    private static let challengeTypes: Set<String> = [
        "challengeEvent", "challenge", "reminderRecurrence", "eventRecurrence", "completion",
        "challengeGroup", "coin", "reward", "rewardPolicy", "reminderSync", "purchase", "bucket",
        "workoutChallengeLink", "workoutEventLink", "streakState", "streakMultiplier", "streakFreezeFactor",
        "abstinenceDifficulty", "abstinenceAwarded", "abstinenceMultiplier",
        "abstinenceRelapse", "abstinenceNotice", "abstinenceException", "abstinenceRewardLink",
        "challengeDuration", "challengeActual", "challengeTimeMembers", "challengeTimePlanned",
        "customCategory", LinkTable.challengeBackupType, ChallengePauseStore.backupType
    ]
    private static let sideTypes: Set<String> = [
        "iconPreference", "reminderRecurrence", "eventRecurrence", "holdingLot", "savingsPlan", "closedPosition", "portfolioLink",
        "marketSymbol", "previousClose", "purchaseDate",
        "rewardPolicy", "reminderSync", "streakState", "streakMultiplier", "streakFreezeFactor",
        "abstinenceDifficulty", "abstinenceAwarded", "abstinenceMultiplier",
        "abstinenceRelapse", "abstinenceNotice", "abstinenceException", "abstinenceRewardLink",
        "challengeDuration", "challengeActual", "challengeTimeMembers", "challengeTimePlanned",
        "customCategory", "briefingWeekday",
        "primaryIncome", "secondaryIncome", "incomeAssignment", "expenseGroupAssignment",
        "workoutChallengeLink", "workoutEventLink", "appPreferences", "backupScope", "workoutSnapshot",
        LinkTable.challengeBackupType, ChallengePauseStore.backupType,
        LinkTable.backupType, TransferForecastStore.backupType, NoticeTemplateStore.backupType,
        ContractTermsStore.backupType
    ]

    /// Reads every stored model and writes the chosen scope as a backup file.
    ///
    /// - Parameters:
    ///   - context: The database context.
    ///   - scope: The part of the app to back up.
    ///   - workoutSnapshot: The training and meal file, which lives outside the database.
    /// - Returns: The backup file's data.
    static func exportAll(context: ModelContext, scope: BackupScope, workoutSnapshot: Data?) throws -> Data {
        try exportData(
            accounts: try context.fetch(FetchDescriptor<Account>(sortBy: [SortDescriptor(\.name)])),
            entries: try context.fetch(FetchDescriptor<LedgerEntry>()),
            splits: try context.fetch(FetchDescriptor<TransactionSplit>()),
            fixedCosts: try context.fetch(FetchDescriptor<FixedCost>()),
            variableBudgets: try context.fetch(FetchDescriptor<VariableBudget>()),
            pools: try context.fetch(FetchDescriptor<BudgetPool>()),
            forecasts: try context.fetch(FetchDescriptor<IncomeForecast>()),
            shopping: try context.fetch(FetchDescriptor<ShoppingItem>()),
            debts: try context.fetch(FetchDescriptor<DebtEntry>()),
            groups: try context.fetch(FetchDescriptor<ExpenseGroup>()),
            lines: try context.fetch(FetchDescriptor<ExpenseGroupLine>()),
            holdings: try context.fetch(FetchDescriptor<PortfolioHolding>()),
            calendarEvents: try context.fetch(FetchDescriptor<ChallengeCalendarEvent>()),
            challenges: try context.fetch(FetchDescriptor<ChallengeItem>()),
            completions: try context.fetch(FetchDescriptor<ChallengeCompletion>()),
            challengeGroups: try context.fetch(FetchDescriptor<ChallengeGroup>()),
            coinTransactions: try context.fetch(FetchDescriptor<CoinTransaction>()),
            rewards: try context.fetch(FetchDescriptor<RewardItem>()),
            purchases: try context.fetch(FetchDescriptor<RewardPurchase>()),
            bucketItems: try context.fetch(FetchDescriptor<BucketListItem>()),
            scope: scope,
            workoutSnapshot: workoutSnapshot
        )
    }

    /// Writes the chosen scope as a backup file.
    static func exportData(
        accounts: [Account],
        entries: [LedgerEntry],
        splits: [TransactionSplit],
        fixedCosts: [FixedCost],
        variableBudgets: [VariableBudget],
        pools: [BudgetPool],
        forecasts: [IncomeForecast],
        shopping: [ShoppingItem],
        debts: [DebtEntry],
        groups: [ExpenseGroup],
        lines: [ExpenseGroupLine],
        holdings: [PortfolioHolding],
        calendarEvents: [ChallengeCalendarEvent],
        challenges: [ChallengeItem],
        completions: [ChallengeCompletion],
        challengeGroups: [ChallengeGroup],
        coinTransactions: [CoinTransaction],
        rewards: [RewardItem],
        purchases: [RewardPurchase],
        bucketItems: [BucketListItem],
        scope: BackupScope = .all,
        workoutSnapshot: Data? = nil
    ) throws -> Data {
        var records: [BackupRecord] = []
        records += accounts.map {
            BackupRecord(type: "account", id: $0.id, strings: [$0.name, $0.kindRaw, $0.iban], booleans: [$0.isLiquid, $0.isMain], dates: [$0.createdAt], uuids: [$0.parentAccountID])
        }
        records += entries.map {
            BackupRecord(type: "entry", id: $0.id, strings: [$0.title, $0.notes, $0.kindRaw, $0.importFingerprint ?? ""], integers: [$0.amountCents], dates: [$0.date, $0.createdAt], uuids: [$0.accountID, $0.fromAccountID, $0.toAccountID, $0.fixedCostID, $0.variableBudgetID, $0.shoppingItemID])
        }
        records += splits.map {
            BackupRecord(type: "split", id: $0.id, strings: [$0.kindRaw, $0.periodKey], integers: [$0.amountCents], uuids: [$0.transactionID, $0.targetID])
        }
        records += fixedCosts.map {
            BackupRecord(type: "fixed", id: $0.id, strings: [$0.name, $0.cadenceRaw, $0.dueRuleRaw], integers: [$0.amountCents, $0.dayOfMonth], booleans: [$0.isActive], dates: [$0.firstChargeDate, $0.endChargeDate], uuids: [$0.accountID])
        }
        records += variableBudgets.map {
            BackupRecord(type: "variable", id: $0.id, strings: [$0.name, $0.notes], integers: [$0.monthlyAmountCents], dates: [$0.createdAt], uuids: [$0.accountID])
        }
        records += pools.map {
            BackupRecord(type: "pool", id: $0.id, strings: [$0.name, $0.periodModeRaw], integers: [$0.amountCents, $0.salaryStartDay], booleans: [$0.isScalable, $0.isActive], dates: [$0.createdAt], uuids: [$0.accountID])
        }
        records += forecasts.map {
            BackupRecord(type: "forecast", id: $0.id, strings: [$0.name, $0.cadenceRaw, $0.dueRuleRaw], integers: [$0.amountCents, $0.dayOfMonth], booleans: [$0.isActive], dates: [$0.firstPaymentDate, $0.endPaymentDate], uuids: [$0.accountID])
        }
        records += shopping.map {
            BackupRecord(type: "shopping", id: $0.id, strings: [$0.name, $0.groupName, $0.urlString, $0.notes], integers: [$0.amountCents], booleans: [$0.isPurchased], dates: [$0.plannedDate, $0.createdAt])
        }
        records += debts.map {
            BackupRecord(type: "debt", id: $0.id, strings: [$0.contactName, $0.title, $0.directionRaw], integers: [$0.amountCents], booleans: [$0.isSettled], dates: [$0.date])
        }
        records += groups.map {
            BackupRecord(type: "group", id: $0.id, strings: [$0.name, $0.notes], dates: [$0.date])
        }
        records += lines.map {
            BackupRecord(type: "line", id: $0.id, strings: [$0.name], integers: [$0.amountCents, $0.sortOrder], uuids: [$0.groupID])
        }
        records += holdings.map {
            BackupRecord(type: "holding", id: $0.id, strings: [$0.name, $0.symbol], integers: [$0.purchasePriceCents, $0.currentPriceCents], doubles: [$0.quantity], dates: [$0.updatedAt], uuids: [$0.accountID])
        }
        records += holdings.compactMap { holding in
            MarketSymbolStore.symbol(for: holding.id).map {
                BackupRecord(type: "marketSymbol", id: holding.id, strings: [$0])
            }
        }
        records += holdings.compactMap { holding in
            PreviousCloseStore.cents(for: holding.id).map {
                BackupRecord(type: "previousClose", id: holding.id, integers: [$0])
            }
        }
        records += holdings.compactMap { holding in
            HoldingPurchaseDateStore.date(for: holding.id).map {
                BackupRecord(type: "purchaseDate", id: holding.id, dates: [$0])
            }
        }
        records += HoldingLotStore.allByHolding().flatMap { holdingID, lots in
            lots.map { lot in
                BackupRecord(
                    type: "holdingLot",
                    id: lot.id,
                    strings: [lot.source],
                    integers: [lot.unitPriceCents, lot.amountCents],
                    doubles: [lot.quantity],
                    booleans: [lot.isSale, lot.isSavingsPlan],
                    dates: [lot.date],
                    uuids: [holdingID, lot.ledgerEntryID]
                )
            }
        }
        records += SavingsPlanStore.all().map { plan in
            BackupRecord(
                type: "savingsPlan",
                id: plan.id,
                strings: [plan.isin, plan.name, plan.cadenceRaw],
                integers: [plan.amountCents],
                booleans: [plan.active],
                dates: [plan.lastExecution, plan.historyThrough],
                uuids: [plan.checkingAccountID, plan.portfolioAccountID, plan.holdingID, plan.fixedCostID]
            )
        }
        records += ClosedPositionStore.all().map { closed in
            BackupRecord(
                type: "closedPosition",
                id: UUID(),
                strings: [closed.isin, closed.name, lotsJSON(closed.lots)]
            )
        }
        records += PortfolioLinkStore.allLinks().map { link in
            BackupRecord(type: "portfolioLink", id: link.checkingID, uuids: [link.portfolioID])
        }
        records += calendarEvents.map {
            BackupRecord(type: "challengeEvent", id: $0.id, strings: [$0.title, $0.details, $0.colorHex, $0.icon, $0.externalIdentifier ?? ""], booleans: [$0.isAllDay, $0.isReadOnly], dates: [$0.startDate, $0.endDate], uuids: [$0.linkedChallengeID, $0.linkedChallengeGroupID, $0.linkedRewardID])
        }
        records += challenges.map {
            BackupRecord(type: "challenge", id: $0.id, strings: [$0.title, $0.details, $0.categoryRaw, $0.recurrenceRaw, $0.weeklyDays, $0.externalIdentifier ?? "", $0.groupIDsRaw, $0.priorityRaw], integers: [$0.rewardCoins, $0.streakTarget], booleans: [$0.isArchived, $0.isReadOnly], dates: [$0.startDate, $0.endDate, $0.createdAt], uuids: [$0.groupIDs.first])
        }
        records += challenges.compactMap { challenge in
            guard let externalIdentifier = challenge.externalIdentifier,
                  let metadata = ReminderLinkStore.metadata(for: externalIdentifier)
            else {
                return nil
            }
            return BackupRecord(
                type: "reminderRecurrence",
                id: challenge.id,
                strings: [externalIdentifier, metadata.recurrence.rawValue],
                integers: [metadata.interval] + metadata.weekdays.sorted(),
                dates: [metadata.endDate]
            )
        }
        var exportedEventRecurrence = Set<String>()
        records += calendarEvents.compactMap { event -> BackupRecord? in
            guard let externalIdentifier = event.externalIdentifier,
                  !externalIdentifier.hasPrefix("reminder:"),
                  exportedEventRecurrence.insert(externalIdentifier).inserted,
                  let metadata = EventRecurrenceStore.metadata(for: externalIdentifier)
            else {
                return nil
            }
            return BackupRecord(
                type: "eventRecurrence",
                id: event.id,
                strings: [externalIdentifier, metadata.recurrence.rawValue],
                integers: [metadata.interval] + metadata.weekdays.sorted(),
                dates: [metadata.endDate]
            )
        }
        records += completions.map {
            BackupRecord(type: "completion", id: $0.id, integers: [$0.earnedCoins], dates: [$0.date], uuids: [$0.challengeID])
        }
        records += challengeGroups.map {
            BackupRecord(type: "challengeGroup", id: $0.id, strings: [$0.title, $0.details, $0.colorHex], dates: [$0.startDate])
        }
        records += coinTransactions.map {
            BackupRecord(type: "coin", id: $0.id, strings: [$0.title], integers: [$0.amount], dates: [$0.date], uuids: [$0.referenceID])
        }
        records += rewards.map {
            BackupRecord(type: "reward", id: $0.id, strings: [$0.title, $0.details, $0.icon, $0.colorHex, $0.urlString], integers: [$0.price], booleans: [$0.isActive], uuids: [$0.bucketListItemID])
        }
        records += rewards.map {
            BackupRecord(
                type: "rewardPolicy",
                id: $0.id,
                booleans: [RewardPolicyStore.allowsMultiplePurchases(for: $0.id)]
            )
        }
        records += challenges.map {
            BackupRecord(
                type: "reminderSync",
                id: $0.id,
                booleans: [ReminderSyncPreference.isEnabled(for: $0.id)]
            )
        }
        records += StreakSettings.exportStateRecords()
        records += StreakSettings.exportMultiplierRecords()
        records.append(StreakSettings.exportFreezeFactorRecord())
        records += ChallengePauseStore.exportRecords()
        records += AbstinenceSettings.exportRecords()
        records += ChallengeTimeStore.exportRecords()
        records += ChallengeCategoryStore.exportRecords()
        records += LififyNotifications.exportWeekdayRecords()
        records += purchases.map {
            BackupRecord(type: "purchase", id: $0.id, strings: [$0.title], integers: [$0.price], dates: [$0.date], uuids: [$0.rewardID])
        }
        records += bucketItems.map {
            BackupRecord(type: "bucket", id: $0.id, strings: [$0.title, $0.details], integers: [$0.targetYear], booleans: [$0.isCompleted], uuids: [$0.linkedRewardID])
        }
        records += (entries.map(\.id) + fixedCosts.map(\.id) + challenges.map(\.id)).compactMap { id in
            IconPreferenceStore.storedIcon(for: id).map {
                BackupRecord(type: "iconPreference", id: id, strings: [$0])
            }
        }
        let defaults = AppDefaults.store
        records += LinkTable.exportRecords()
        records += TransferForecastStore.exportRecords()
        records += NoticeTemplateStore.exportRecords()
        records += ContractTermsStore.exportRecords()
        if let forecastID = IncomeAssignmentStore.primaryForecastID {
            records.append(BackupRecord(
                type: "primaryIncome",
                id: forecastID,
                strings: [IncomeAssignmentStore.primaryIBAN ?? ""]
            ))
        }
        let secondary = IncomeAssignmentStore.secondaryMappings()
        records += secondary.compactMap { iban, forecastID in
            UUID(uuidString: forecastID).map {
                BackupRecord(type: "secondaryIncome", id: $0, strings: [iban])
            }
        }
        let assignments = IncomeAssignmentStore.entryAssignments()
        records += assignments.compactMap { entryID, forecastID in
            guard let entryID = UUID(uuidString: entryID),
                  let forecastID = UUID(uuidString: forecastID)
            else {
                return nil
            }
            return BackupRecord(type: "incomeAssignment", id: entryID, uuids: [forecastID])
        }
        records += ExpenseGroupAssignmentStore.pairs().map { pair in
            BackupRecord(type: "expenseGroupAssignment", id: pair.entryID, uuids: [pair.groupID])
        }
        records += WorkoutLinkStore.challengePairs().map { pair in
            BackupRecord(type: "workoutChallengeLink", id: pair.planID, uuids: [pair.challengeID])
        }
        records += WorkoutLinkStore.eventPairs().map { pair in
            BackupRecord(type: "workoutEventLink", id: pair.planID, booleans: [pair.managed], uuids: [pair.eventID])
        }
        records.append(BackupRecord(
            type: "appPreferences",
            id: UUID(),
            strings: [
                defaults.string(forKey: "userName") ?? "",
                defaults.string(forKey: "dashboardPeriodMode") ?? DashboardPeriodMode.calendarMonth.rawValue,
                defaults.string(forKey: "appLanguage") ?? "de",
                defaults.string(forKey: "appTheme") ?? AppTheme.system.rawValue,
                UserProfile.birthRaw(defaults: defaults),
                UserProfile.awardedYearRaw(defaults: defaults),
                defaults.string(forKey: AppPalette.storageKey) ?? AppPalette.green.rawValue,
                UserBody.heightText(defaults: defaults),
                UserBody.weightText(defaults: defaults),
                UserBody.current(defaults: defaults).sex.rawValue,
                UserBody.current(defaults: defaults).goal.rawValue,
                MealLog.exportJSON()
            ]
        ))
        records = scopedRecords(
            records,
            scope: scope,
            financeIconIDs: Set(entries.map(\.id) + fixedCosts.map(\.id)),
            challengeIconIDs: Set(challenges.map(\.id))
        )
        records.append(BackupRecord(type: "backupScope", id: UUID(), strings: [scope.rawValue]))
        if let snapshot = BackupDefaults.record(scope: scope) {
            records.append(snapshot)
        }
        if scope == .training {
            records.append(BackupRecord(type: mealLogType, id: UUID(), strings: [MealLog.exportJSON()]))
        }
        if scope == .all || scope == .training {
            records.append(BackupRecord(type: mealFavoritesType, id: UUID(), strings: [MealFavorites.exportJSON()]))
            records.append(BackupRecord(type: mealPlanType, id: UUID(), strings: [MealPlanStore.exportJSON()]))
            records.append(BackupRecord(type: dayRatingsType, id: UUID(), strings: [DayRatingStore.exportJSON()]))
        }
        if scope == .all || scope == .training, let workoutSnapshot, !workoutSnapshot.isEmpty {
            records.append(BackupRecord(
                type: "workoutSnapshot",
                id: UUID(),
                strings: [String(decoding: workoutSnapshot, as: UTF8.self)]
            ))
        }
        let backup = LififyBackup(version: 1, exportedAt: .now, records: records)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(backup)
    }

    /// Restores one backup file.
    @MainActor
    static func restore(data: Data, into context: ModelContext) throws {
        try restore(payloads: [data], into: context)
    }

    /// Restores several files in a safe order and returns their scopes.
    @discardableResult
    @MainActor
    static func restore(payloads: [Data], into context: ModelContext) throws -> [BackupScope] {
        guard !payloads.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
        var decoded: [(BackupScope, LififyBackup)] = []
        for data in payloads {
            let backup = try decode(data)
            decoded.append((scope(of: backup), backup))
        }
        for wanted in BackupScope.restoreOrder {
            for (scope, backup) in decoded where scope == wanted {
                switch scope {
                case .all:
                    try restoreAll(backup, into: context)
                case .finance:
                    try restoreFinance(backup, into: context)
                case .challenges:
                    try restoreChallenges(backup, into: context)
                case .training:
                    try restoreTraining(backup, into: context)
                }
            }
        }
        return decoded.map(\.0)
    }

    /// Decodes a backup file.
    private static func decode(_ data: Data) throws -> LififyBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let backup = try decoder.decode(LififyBackup.self, from: data)
        guard backup.version == 1 else { throw CocoaError(.fileReadUnsupportedScheme) }
        return backup
    }

    /// Reads the scope of a backup file.
    static func scope(ofData data: Data) throws -> BackupScope {
        scope(of: try decode(data))
    }

    /// Reads the scope of a decoded backup.
    static func scope(of backup: LififyBackup) -> BackupScope {
        BackupScope(rawValue: backup.records.first { $0.type == "backupScope" }?.strings.first ?? "") ?? .all
    }

    /// Builds the message after a restore.
    static func restoredMessage(_ scopes: [BackupScope]) -> String {
        let names = BackupScope.restoreOrder.filter { scopes.contains($0) }.map(\.restoreName)
        let list = names.isEmpty ? BackupScope.all.restoreName : names.joined(separator: ", ")
        return String(format: Strings.General.restored, list)
    }

    /// Deletes user data and keeps the accounts.
    static func deleteUserData(from context: ModelContext) throws {
        let sideStores = try sideStoreKeys(in: context)
        try clear(context, includingAccounts: false)
        try context.save()
        clearSideStores(sideStores)
        resetFinanceSideStores()
        WorkoutLinkStore.reset()
        StreakSettings.removeAllChallenges()
        StreakSettings.resetMultipliers()
        StreakSettings.resetFreezeFactor()
        AbstinenceSettings.reset()
        ChallengeTimeStore.reset()
        ChallengePauseStore.reset()
        ChallengeCategoryStore.reset()
        LififyNotifications.resetWeekdayClocks()
    }

    /// Deletes finance data and keeps the accounts.
    static func deleteFinanceData(from context: ModelContext) throws {
        let sideStores = try financeSideKeys(in: context)
        try clearFinance(context, includingAccounts: false)
        try context.save()
        clearSideStores(sideStores)
        resetFinanceSideStores()
        HoldingLotStore.reset()
        SavingsPlanStore.reset()
        ClosedPositionStore.reset()
    }

    /// Deletes challenge data.
    static func deleteChallengeData(from context: ModelContext) throws {
        let sideStores = try challengeSideKeys(in: context)
        try clearChallenges(context)
        try context.save()
        clearSideStores(sideStores)
        WorkoutLinkStore.reset()
        StreakSettings.removeAllChallenges()
        StreakSettings.resetMultipliers()
        StreakSettings.resetFreezeFactor()
        AbstinenceSettings.reset()
        ChallengeTimeStore.reset()
        ChallengePauseStore.reset()
        ChallengeCategoryStore.reset()
    }

    /// Removes training and meals with their photos. Fast-food charges of those meals are refunded.
    static func deleteHealthData(from context: ModelContext) throws {
        for meal in MealLog.all() {
            NutritionLedger.forget(meal, context: context)
            MealPhotoStore.remove(meal.photoName)
        }
        MealLog.reset()
        MealFavorites.reset()
        MealPlanStore.reset()
        DayRatingStore.reset()
        MealPhotoStore.removeAll()
        WorkoutLinkStore.reset()
        ExerciseImageStore.removeAll()
        WorkoutStore.clearStored()
    }

    /// Resets the whole app.
    static func resetApp(from context: ModelContext) throws {
        let sideStores = try sideStoreKeys(in: context)
        try clear(context, includingAccounts: true)
        try context.save()
        clearSideStores(sideStores)
        resetFinanceSideStores()
        WorkoutLinkStore.reset()
        HoldingLotStore.reset()
        SavingsPlanStore.reset()
        ClosedPositionStore.reset()
        StreakSettings.reset()
        AbstinenceSettings.reset()
        ChallengeTimeStore.reset()
        ChallengePauseStore.reset()
        ChallengeCategoryStore.reset()
        LififyNotifications.resetWeekdayClocks()
        UserProfile.reset()
        UserBody.reset()
        MealLog.reset()
        MealFavorites.reset()
        MealPlanStore.reset()
        DayRatingStore.reset()
        FundCompositionStore.removeAll()
    }

    /// Replaces all data with a full backup.
    @MainActor
    private static func restoreAll(_ backup: LififyBackup, into context: ModelContext) throws {
        let oldSideStores = try sideStoreKeys(in: context)
        try clear(context, includingAccounts: true)
        for record in backup.records where !sideTypes.contains(record.type) {
            insert(record, into: context)
        }
        try context.save()
        clearSideStores(oldSideStores)
        resetFinanceSideStores()
        WorkoutLinkStore.reset()
        StreakSettings.reset()
        AbstinenceSettings.reset()
        ChallengeTimeStore.reset()
        ChallengePauseStore.reset()
        ChallengeCategoryStore.reset()
        LififyNotifications.resetWeekdayClocks()
        clearBudgetAccountsIfCarried(by: backup)
        clearChallengeLinksIfCarried(by: backup)
        for record in backup.records where sideTypes.contains(record.type) {
            insert(record, into: context)
        }
        BackupDefaults.restore(from: backup.records, scope: .all)
        try restoreWorkoutSnapshot(from: backup, required: false)
    }

    /// Replaces finance data with a finance backup.
    @MainActor
    private static func restoreFinance(_ backup: LififyBackup, into context: ModelContext) throws {
        let oldSideStores = try financeSideKeys(in: context)
        try clearFinance(context, includingAccounts: false)
        try context.save()
        clearSideStores(oldSideStores)
        resetFinanceSideStores()
        let accounts = try context.fetch(FetchDescriptor<Account>())
        if backup.records.contains(where: { $0.type == "account" && $0.booleans.count > 1 && $0.booleans[1] }) {
            accounts.forEach { $0.isMain = false }
        }
        let accountsByID = Dictionary(uniqueKeysWithValues: accounts.map { ($0.id, $0) })
        for record in backup.records where record.type == "account" {
            if let existing = accountsByID[record.id] {
                applyAccount(record, to: existing)
            } else {
                insert(record, into: context)
            }
        }
        for record in backup.records where financeTypes.contains(record.type) && record.type != "account" && !sideTypes.contains(record.type) {
            insert(record, into: context)
        }
        try context.save()
        clearBudgetAccountsIfCarried(by: backup)
        for record in backup.records where financeTypes.contains(record.type) && sideTypes.contains(record.type) {
            insert(record, into: context)
        }
        let challengeIcons = Set(try context.fetch(FetchDescriptor<ChallengeItem>()).map(\.id))
        for record in backup.records where record.type == "iconPreference" && !challengeIcons.contains(record.id) {
            insert(record, into: context)
        }
        BackupDefaults.restore(from: backup.records, scope: .finance)
    }

    /// Replaces challenge data with a challenge backup.
    @MainActor
    private static func restoreChallenges(_ backup: LififyBackup, into context: ModelContext) throws {
        let oldSideStores = try challengeSideKeys(in: context)
        try clearChallenges(context)
        try context.save()
        clearSideStores(oldSideStores)
        WorkoutLinkStore.reset()
        StreakSettings.reset()
        AbstinenceSettings.reset()
        ChallengeTimeStore.reset()
        ChallengePauseStore.reset()
        ChallengeCategoryStore.reset()
        for record in backup.records where challengeTypes.contains(record.type) && !sideTypes.contains(record.type) {
            insert(record, into: context)
        }
        try context.save()
        clearChallengeLinksIfCarried(by: backup)
        for record in backup.records where challengeTypes.contains(record.type) && sideTypes.contains(record.type) {
            insert(record, into: context)
        }
        let entryIDs = try context.fetch(FetchDescriptor<LedgerEntry>()).map(\.id)
        let costIDs = try context.fetch(FetchDescriptor<FixedCost>()).map(\.id)
        let keptIcons = Set(entryIDs + costIDs)
        for record in backup.records where record.type == "iconPreference" && !keptIcons.contains(record.id) {
            insert(record, into: context)
        }
        BackupDefaults.restore(from: backup.records, scope: .challenges)
    }

    /// Replaces training and meals with a Health backup.
    private static func restoreTraining(_ backup: LififyBackup, into context: ModelContext) throws {
        try restoreWorkoutSnapshot(from: backup, required: true)
        WorkoutLinkStore.reset()
        for record in backup.records where record.type == "workoutChallengeLink" || record.type == "workoutEventLink" {
            insertLink(record)
        }
        if let favorites = backup.records.first(where: { $0.type == mealFavoritesType }) {
            MealFavorites.restore(json: favorites.strings.first ?? "")
        }
        if let plan = backup.records.first(where: { $0.type == mealPlanType }) {
            MealPlanStore.restore(json: plan.strings.first ?? "")
        }
        if let ratings = backup.records.first(where: { $0.type == dayRatingsType }) {
            DayRatingStore.restore(json: ratings.strings.first ?? "")
        }
        // A training file from before 0.5.5 has no meal list and leaves the meals alone.
        guard let mealLog = backup.records.first(where: { $0.type == mealLogType }) else { return }
        let previous = MealLog.all()
        MealLog.restore(json: mealLog.strings.first ?? "")
        NutritionLedger.reconcileCharges(previous: previous, context: context)
        NutritionLedger.settle(context: context, sessions: WorkoutStore().sessions)
    }

    /// Returns the records of the given types.
    private static func scopedRecords(
        _ records: [BackupRecord],
        scope: BackupScope,
        financeIconIDs: Set<UUID>,
        challengeIconIDs: Set<UUID>
    ) -> [BackupRecord] {
        switch scope {
        case .all:
            return records
        case .finance:
            return records.filter { record in
                if record.type == "iconPreference" { return financeIconIDs.contains(record.id) }
                return financeTypes.contains(record.type)
            }
        case .challenges:
            return records.filter { record in
                if record.type == "iconPreference" { return challengeIconIDs.contains(record.id) }
                return challengeTypes.contains(record.type)
            }
        case .training:
            return records.filter { $0.type == "workoutChallengeLink" || $0.type == "workoutEventLink" }
        }
    }

    /// Restores the training file from a backup.
    private static func restoreWorkoutSnapshot(from backup: LififyBackup, required: Bool) throws {
        guard let text = backup.records.first(where: { $0.type == "workoutSnapshot" })?.strings.first,
              let data = text.data(using: .utf8),
              !data.isEmpty
        else {
            if required { throw CocoaError(.fileReadCorruptFile) }
            return
        }
        try WorkoutStore.replaceStoredSnapshot(data)
    }

    /// A file from before 0.5.5 has no budget accounts, so the current ones stay.
    private static func clearBudgetAccountsIfCarried(by backup: LififyBackup) {
        guard backup.records.contains(where: { $0.type == BackupDefaults.recordType }) else { return }
        VariableBudgetAccounts.reset()
    }

    /// Clears challenge links when the backup carries its own.
    private static func clearChallengeLinksIfCarried(by backup: LififyBackup) {
        guard backup.records.contains(where: { $0.type == BackupDefaults.recordType }) else { return }
        LinkKind.challengeRecords.forEach(LinkTable.clear)
    }

    /// Clears all finance side stores.
    private static func resetFinanceSideStores() {
        IncomeAssignmentStore.reset()
        ExpenseGroupAssignmentStore.reset()
        RefundLinkStore.reset()
        TransferForecastStore.reset()
        ForecastSkipStore.reset()
        ForecastPeriodLinkStore.reset()
        ForecastMatchRejectionStore.reset()
        HoldingLotStore.reset()
        SavingsPlanStore.reset()
        ClosedPositionStore.reset()
        BankImportCursor.reset()
        NoticeTemplateStore.reset()
        ContractTermsStore.reset()
    }

    /// Encodes lots for a backup record.
    private static func lotsJSON(_ lots: [HoldingLot]) -> String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(lots) else { return "[]" }
        return String(decoding: data, as: UTF8.self)
    }

    /// Copies backed-up values onto an account.
    private static func applyAccount(_ record: BackupRecord, to account: Account) {
        func string(_ index: Int) -> String { record.strings.indices.contains(index) ? record.strings[index] : "" }
        account.name = string(0)
        if record.strings.indices.contains(1) { account.kindRaw = record.strings[1] }
        if record.strings.indices.contains(2) { account.iban = record.strings[2] }
        if record.booleans.indices.contains(0) { account.isLiquid = record.booleans[0] }
        if record.booleans.indices.contains(1) { account.isMain = record.booleans[1] }
        if record.dates.indices.contains(0), let created = record.dates[0] { account.createdAt = created }
        if record.uuids.indices.contains(0) { account.parentAccountID = record.uuids[0] }
    }

    /// Restores one finance link.
    private static func insertLink(_ record: BackupRecord) {
        func uuid(_ index: Int) -> UUID? { record.uuids.indices.contains(index) ? record.uuids[index] : nil }
        func bool(_ index: Int) -> Bool { record.booleans.indices.contains(index) ? record.booleans[index] : false }
        switch record.type {
        case "workoutChallengeLink":
            if let challengeID = uuid(0) {
                WorkoutLinkStore.link(planID: record.id, challengeID: challengeID)
            }
        case "workoutEventLink":
            if let eventID = uuid(0) {
                WorkoutLinkStore.link(planID: record.id, eventID: eventID, managed: bool(0))
            }
        default:
            break
        }
    }

    /// Deletes all database rows that a backup replaces.
    @MainActor
    private static func clear(_ context: ModelContext, includingAccounts: Bool) throws {
        try clearFinance(context, includingAccounts: includingAccounts)
        try clearChallenges(context)
        try context.fetch(FetchDescriptor<SavedArticle>()).forEach { context.delete($0) }
    }

    /// Deletes the finance rows.
    @MainActor
    private static func clearFinance(_ context: ModelContext, includingAccounts: Bool) throws {
        try context.fetch(FetchDescriptor<TransactionSplit>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<LedgerEntry>()).forEach { context.delete($0) }
        if includingAccounts {
            try context.fetch(FetchDescriptor<Account>()).forEach { context.delete($0) }
        }
        try context.fetch(FetchDescriptor<FixedCost>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<VariableBudget>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<BudgetPool>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<IncomeForecast>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<ShoppingItem>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<DebtEntry>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<ExpenseGroupLine>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<ExpenseGroup>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<PortfolioHolding>()).forEach { context.delete($0) }
    }

    /// Deletes the challenge rows and simulated-day records.
    @MainActor
    private static func clearChallenges(_ context: ModelContext) throws {
        try context.fetch(FetchDescriptor<ChallengeCalendarEvent>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<ChallengeCompletion>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<ChallengeItem>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<ChallengeGroup>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<CoinTransaction>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<RewardPurchase>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<RewardItem>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<BucketListItem>()).forEach { context.delete($0) }
        LinkTable.clear(.simulatedEffects)
    }

    /// The identifiers whose side data must go with their rows.
    private struct SideStoreKeys {
        var iconIDs: [UUID] = []
        var reminderIdentifiers: [String] = []
        var eventIdentifiers: [String] = []
        var holdingIDs: [UUID] = []
        var rewardIDs: [UUID] = []
    }

    /// Collects the identifiers of all rows.
    private static func sideStoreKeys(in context: ModelContext) throws -> SideStoreKeys {
        var keys = try financeSideKeys(in: context)
        let challenges = try challengeSideKeys(in: context)
        keys.iconIDs += challenges.iconIDs
        keys.reminderIdentifiers += challenges.reminderIdentifiers
        keys.eventIdentifiers += challenges.eventIdentifiers
        keys.rewardIDs += challenges.rewardIDs
        return keys
    }

    /// Collects the identifiers of finance rows.
    private static func financeSideKeys(in context: ModelContext) throws -> SideStoreKeys {
        var keys = SideStoreKeys()
        keys.iconIDs += try context.fetch(FetchDescriptor<LedgerEntry>()).map(\.id)
        keys.iconIDs += try context.fetch(FetchDescriptor<FixedCost>()).map(\.id)
        keys.holdingIDs = try context.fetch(FetchDescriptor<PortfolioHolding>()).map(\.id)
        return keys
    }

    /// Collects the identifiers of challenge rows.
    private static func challengeSideKeys(in context: ModelContext) throws -> SideStoreKeys {
        var keys = SideStoreKeys()
        let challenges = try context.fetch(FetchDescriptor<ChallengeItem>())
        keys.iconIDs += challenges.map(\.id)
        keys.reminderIdentifiers += challenges.compactMap(\.externalIdentifier)
        let calendarEvents = try context.fetch(FetchDescriptor<ChallengeCalendarEvent>())
        keys.reminderIdentifiers += calendarEvents
            .filter(\.isReminderSuggestion)
            .compactMap(\.externalIdentifier)
        keys.eventIdentifiers += calendarEvents.compactMap(\.externalIdentifier).filter { !$0.hasPrefix("reminder:") }
        keys.rewardIDs = try context.fetch(FetchDescriptor<RewardItem>()).map(\.id)
        return keys
    }

    /// Removes the side data of the collected identifiers.
    private static func clearSideStores(_ keys: SideStoreKeys) {
        keys.iconIDs.forEach {
            IconPreferenceStore.remove(for: $0)
            ReminderSyncPreference.remove(for: $0)
        }
        keys.reminderIdentifiers.forEach { ReminderLinkStore.remove(for: $0) }
        keys.eventIdentifiers.forEach { EventRecurrenceStore.remove(for: $0) }
        keys.holdingIDs.forEach {
            MarketSymbolStore.remove(for: $0)
            PreviousCloseStore.remove(for: $0)
            HoldingPurchaseDateStore.remove(for: $0)
        }
        keys.rewardIDs.forEach { RewardPolicyStore.remove(for: $0) }
    }

    /// Inserts one backed-up row.
    @MainActor
    private static func insert(_ r: BackupRecord, into context: ModelContext) {
        func string(_ index: Int) -> String { r.strings.indices.contains(index) ? r.strings[index] : "" }
        func int(_ index: Int) -> Int { r.integers.indices.contains(index) ? r.integers[index] : 0 }
        func bool(_ index: Int) -> Bool { r.booleans.indices.contains(index) ? r.booleans[index] : false }
        func date(_ index: Int) -> Date? { r.dates.indices.contains(index) ? r.dates[index] : nil }
        func uuid(_ index: Int) -> UUID? { r.uuids.indices.contains(index) ? r.uuids[index] : nil }

        switch r.type {
        case "account":
            context.insert(Account(id: r.id, name: string(0), kind: AccountKind(rawValue: string(1)) ?? .checking, isLiquid: bool(0), isMain: bool(1), iban: string(2), parentAccountID: uuid(0), createdAt: date(0) ?? .now))
        case "entry":
            context.insert(LedgerEntry(id: r.id, date: date(0) ?? .now, title: string(0), notes: string(1), amountCents: int(0), kind: LedgerKind(rawValue: string(2)) ?? .expense, accountID: uuid(0), fromAccountID: uuid(1), toAccountID: uuid(2), fixedCostID: uuid(3), variableBudgetID: uuid(4), shoppingItemID: uuid(5), importFingerprint: string(3).isEmpty ? nil : string(3), createdAt: date(1) ?? .now))
        case "split":
            if let transaction = uuid(0), let target = uuid(1) { context.insert(TransactionSplit(id: r.id, transactionID: transaction, targetID: target, kind: SplitKind(rawValue: string(0)) ?? .variableBudget, periodKey: string(1), amountCents: int(0))) }
        case "fixed":
            context.insert(FixedCost(id: r.id, name: string(0), amountCents: int(0), accountID: uuid(0), cadence: Cadence(rawValue: string(1)) ?? .monthly, firstChargeDate: date(0) ?? .now, endChargeDate: date(1), dueRule: DueRule(rawValue: string(2)) ?? .calendarDay, dayOfMonth: int(1), isActive: bool(0)))
        case "variable":
            context.insert(VariableBudget(id: r.id, name: string(0), monthlyAmountCents: int(0), accountID: uuid(0), notes: string(1), createdAt: date(0) ?? .now))
        case "pool":
            context.insert(BudgetPool(id: r.id, name: string(0), amountCents: int(0), accountID: uuid(0), periodMode: BudgetPeriodMode(rawValue: string(1)) ?? .salaryPeriod, salaryStartDay: int(1), isScalable: bool(0), isActive: bool(1), createdAt: date(0) ?? .now))
        case "forecast":
            context.insert(IncomeForecast(id: r.id, name: string(0), amountCents: int(0), accountID: uuid(0), cadence: Cadence(rawValue: string(1)) ?? .monthly, firstPaymentDate: date(0) ?? .now, endPaymentDate: date(1), dueRule: DueRule(rawValue: string(2)) ?? .calendarDay, dayOfMonth: int(1), isActive: bool(0)))
        case "shopping":
            context.insert(ShoppingItem(id: r.id, name: string(0), amountCents: int(0), plannedDate: date(0), groupName: string(1), urlString: string(2), notes: string(3), isPurchased: bool(0), createdAt: date(1) ?? .now))
        case "debt":
            context.insert(DebtEntry(id: r.id, contactName: string(0), title: string(1), amountCents: int(0), direction: DebtDirection(rawValue: string(2)) ?? .owedToMe, date: date(0) ?? .now, isSettled: bool(0)))
        case "group":
            context.insert(ExpenseGroup(id: r.id, name: string(0), date: date(0) ?? .now, notes: string(1)))
        case "line":
            if let group = uuid(0) { context.insert(ExpenseGroupLine(id: r.id, groupID: group, name: string(0), amountCents: int(0), sortOrder: int(1))) }
        case "holding":
            context.insert(PortfolioHolding(id: r.id, accountID: uuid(0), name: string(0), symbol: string(1), quantity: r.doubles.first ?? 0, purchasePriceCents: int(0), currentPriceCents: int(1), updatedAt: date(0) ?? .now))
        case "marketSymbol":
            if !string(0).isEmpty { MarketSymbolStore.set(string(0), for: r.id) }
        case "previousClose":
            PreviousCloseStore.set(int(0), for: r.id)
        case "purchaseDate":
            if let purchased = date(0) { HoldingPurchaseDateStore.set(purchased, for: r.id) }
        case "holdingLot":
            guard let holdingID = uuid(0) else { break }
            HoldingLotStore.add(
                HoldingLot(
                    id: r.id,
                    date: date(0) ?? .now,
                    quantity: r.doubles.first ?? 0,
                    unitPriceCents: int(0),
                    amountCents: int(1),
                    isSale: bool(0),
                    isSavingsPlan: bool(1),
                    ledgerEntryID: uuid(1),
                    source: string(0)
                ),
                holdingID: holdingID
            )
        case "savingsPlan":
            guard let checkingID = uuid(0), let portfolioID = uuid(1) else { break }
            SavingsPlanStore.upsert(
                SavingsPlanRecord(
                    id: r.id,
                    isin: string(0),
                    name: string(1),
                    amountCents: int(0),
                    cadenceRaw: string(2).isEmpty ? Cadence.monthly.rawValue : string(2),
                    checkingAccountID: checkingID,
                    portfolioAccountID: portfolioID,
                    holdingID: uuid(2),
                    lastExecution: date(0) ?? .now,
                    historyThrough: date(1) ?? date(0) ?? .now,
                    active: bool(0),
                    fixedCostID: uuid(3)
                )
            )
        case "closedPosition":
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let lots = (try? decoder.decode([HoldingLot].self, from: Data(string(2).utf8))) ?? []
            ClosedPositionStore.archive(isin: string(0), name: string(1), lots: lots)
        case "portfolioLink":
            if let portfolioID = uuid(0) {
                PortfolioLinkStore.link(portfolio: portfolioID, to: r.id)
            }
        case "rewardPolicy":
            RewardPolicyStore.setAllowsMultiplePurchases(bool(0), for: r.id)
        case "reminderSync":
            ReminderSyncPreference.set(bool(0), for: r.id)
        case "challengeEvent":
            context.insert(ChallengeCalendarEvent(id: r.id, title: string(0), details: string(1), startDate: date(0) ?? .now, endDate: date(1) ?? .now, isAllDay: bool(0), colorHex: string(2), icon: string(3), linkedChallengeID: uuid(0), linkedChallengeGroupID: uuid(1), linkedRewardID: uuid(2), externalIdentifier: string(4).isEmpty ? nil : string(4), isReadOnly: bool(1)))
        case "challenge":
            let rawCategory = string(2)
            let challenge = ChallengeItem(id: r.id, title: string(0), details: string(1), category: ChallengeCategory(rawValue: rawCategory) ?? .other, recurrence: ChallengeRecurrence(rawValue: string(3)) ?? .none, startDate: date(0), endDate: date(1), weeklyDays: Set(string(4).split(separator: ",").compactMap { Int($0) }), rewardCoins: int(0), streakTarget: int(1), groupID: uuid(0), isArchived: bool(0), externalIdentifier: string(5).isEmpty ? nil : string(5), isReadOnly: bool(1), createdAt: date(2) ?? .now)
            if !string(6).isEmpty { challenge.groupIDsRaw = string(6) }
            if !rawCategory.isEmpty { challenge.categoryRaw = rawCategory }
            // Backups before 0.7.1 have no priority; they restore as medium.
            challenge.priority = ChallengePriority(rawValue: string(7)) ?? .medium
            context.insert(challenge)
        case "completion":
            if let challengeID = uuid(0) { context.insert(ChallengeCompletion(id: r.id, challengeID: challengeID, date: date(0) ?? .now, earnedCoins: int(0))) }
        case "challengeGroup":
            context.insert(ChallengeGroup(id: r.id, title: string(0), details: string(1), startDate: date(0), colorHex: string(2)))
        case "coin":
            context.insert(CoinTransaction(id: r.id, date: date(0) ?? .now, title: string(0), amount: int(0), referenceID: uuid(0)))
        case "reward":
            context.insert(RewardItem(id: r.id, title: string(0), details: string(1), price: int(0), icon: string(2), colorHex: string(3), urlString: string(4), bucketListItemID: uuid(0), isActive: bool(0)))
        case "purchase":
            if let rewardID = uuid(0) { context.insert(RewardPurchase(id: r.id, rewardID: rewardID, title: string(0), price: int(0), date: date(0) ?? .now)) }
        case "bucket":
            context.insert(BucketListItem(id: r.id, title: string(0), details: string(1), targetYear: int(0), isCompleted: bool(0), linkedRewardID: uuid(0)))
        case "reminderRecurrence":
            let externalIdentifier = string(0)
            if !externalIdentifier.isEmpty,
               let recurrence = ChallengeRecurrence(rawValue: string(1)) {
                ReminderLinkStore.set(
                    ReminderRecurrenceMetadata(
                        recurrence: recurrence,
                        interval: max(int(0), 1),
                        weekdays: Set(r.integers.dropFirst().filter { (1...7).contains($0) }),
                        endDate: date(0)
                    ),
                    for: externalIdentifier
                )
            }
        case "eventRecurrence":
            let externalIdentifier = string(0)
            if !externalIdentifier.isEmpty,
               let recurrence = ChallengeRecurrence(rawValue: string(1)) {
                EventRecurrenceStore.set(
                    ReminderRecurrenceMetadata(
                        recurrence: recurrence,
                        interval: max(int(0), 1),
                        weekdays: Set(r.integers.dropFirst().filter { (1...7).contains($0) }),
                        endDate: date(0)
                    ),
                    for: externalIdentifier
                )
            }
        case "iconPreference":
            if !string(0).isEmpty { IconPreferenceStore.set(string(0), for: r.id) }
        case "primaryIncome":
            IncomeAssignmentStore.setPrimary(iban: string(0), forecastID: r.id)
        case "secondaryIncome":
            IncomeAssignmentStore.addSecondary(iban: string(0), forecastID: r.id)
        case "incomeAssignment":
            if let forecastID = uuid(0) {
                IncomeAssignmentStore.assign(entryID: r.id, to: forecastID)
            }
        case "expenseGroupAssignment":
            if let groupID = uuid(0) {
                let existing = Set(ExpenseGroupAssignmentStore.entryIDs(in: groupID))
                ExpenseGroupAssignmentStore.replace(groupID: groupID, entryIDs: existing.union([r.id]))
            }
        case "workoutChallengeLink", "workoutEventLink":
            insertLink(r)
        case LinkTable.backupType, LinkTable.challengeBackupType:
            LinkTable.restore(r)
        case TransferForecastStore.backupType:
            TransferForecastStore.restore(r)
        case NoticeTemplateStore.backupType:
            NoticeTemplateStore.restore(r)
        case ContractTermsStore.backupType:
            ContractTermsStore.restore(r)
        case "backupScope", "workoutSnapshot", BackupDefaults.recordType, mealLogType:
            break
        case mealFavoritesType:
            MealFavorites.restore(json: string(0))
        case mealPlanType:
            MealPlanStore.restore(json: string(0))
        case dayRatingsType:
            DayRatingStore.restore(json: string(0))
        case "appPreferences":
            UserBody.reset()
            MealLog.reset()
            AppDefaults.store.set(string(0), forKey: "userName")
            AppDefaults.store.set(string(1), forKey: "dashboardPeriodMode")
            AppDefaults.store.set(string(2), forKey: "appLanguage")
            AppDefaults.store.set(string(3), forKey: "appTheme")
            UserProfile.restore(birthRaw: string(4), awardedYearRaw: string(5))
            if AppPalette(rawValue: string(6)) != nil {
                AppDefaults.store.set(string(6), forKey: AppPalette.storageKey)
            }
            if r.strings.count > 7 {
                UserBody.restore(height: string(7), weight: string(8), sex: string(9), goal: string(10))
            }
            if !string(11).isEmpty {
                MealLog.restore(json: string(11))
            }
        case "streakState":
            StreakSettings.restoreState(r)
        case "streakMultiplier":
            StreakSettings.restoreMultiplier(r)
        case "streakFreezeFactor":
            StreakSettings.restoreFreezeFactor(r)
        case ChallengePauseStore.backupType:
            ChallengePauseStore.restore(r)
        case "abstinenceDifficulty":
            AbstinenceSettings.restoreDifficulty(r)
        case "abstinenceAwarded":
            AbstinenceSettings.restoreAwarded(r)
        case "abstinenceMultiplier":
            AbstinenceSettings.restoreMultiplier(r)
        case "abstinenceRelapse":
            AbstinenceSettings.restoreRelapse(r)
        case "abstinenceNotice":
            AbstinenceSettings.restoreNotice(r)
        case "abstinenceException":
            AbstinenceSettings.restoreException(r)
        case "abstinenceRewardLink":
            AbstinenceSettings.restoreRewardLink(r)
        case "challengeDuration":
            ChallengeTimeStore.restoreDuration(r)
        case "challengeActual":
            ChallengeTimeStore.restoreActual(r)
        case "challengeTimeMembers":
            ChallengeTimeStore.restoreMembers(r)
        case "challengeTimePlanned":
            ChallengeTimeStore.restorePlanned(r)
        case "customCategory":
            ChallengeCategoryStore.restore(r)
        case "briefingWeekday":
            LififyNotifications.restoreWeekday(r)
        default:
            break
        }
    }
}
