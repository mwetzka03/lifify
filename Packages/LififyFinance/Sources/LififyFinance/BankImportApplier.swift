import Foundation
import LififyCore
import SwiftData

/// The outcome of a bank import.
public struct BankImportResult {
    public var importedCount: Int
    public var holdingCount: Int
    public var accountName: String
    public var checkingAccountID: UUID
    public var createdSeparateChecking: Bool
    public var entryIDs: [String: UUID]
    public var selectableRows: [ImportedTransaction]
    public var skippedBeforeStart: Int = 0
    public var review: ImportReview = ImportReview()
    /// New bookings the payee rules gave a fixed cost or a variable cost, for the person to check.
    public var autoAssignedIDs: [UUID] = []

    public init(importedCount: Int, holdingCount: Int, accountName: String, checkingAccountID: UUID, createdSeparateChecking: Bool, entryIDs: [String: UUID], selectableRows: [ImportedTransaction], skippedBeforeStart: Int = 0, review: ImportReview = ImportReview(), autoAssignedIDs: [UUID] = []) {
        self.importedCount = importedCount
        self.holdingCount = holdingCount
        self.accountName = accountName
        self.checkingAccountID = checkingAccountID
        self.createdSeparateChecking = createdSeparateChecking
        self.entryIDs = entryIDs
        self.selectableRows = selectableRows
        self.skippedBeforeStart = skippedBeforeStart
        self.review = review
        self.autoAssignedIDs = autoAssignedIDs
    }
}

/// Books an imported statement into the ledger.
@MainActor
public enum BankImportApplier {
    /// Applies a parsed statement to the chosen account.
    ///
    /// - Parameters:
    ///   - document: The parsed statement.
    ///   - destination: The account to import into.
    ///   - currentBalanceCents: The balance the person entered, if any.
    ///   - detectDuplicates: Whether known and similar rows are recognized.
    ///   - context: The database context.
    /// - Returns: What was imported and which questions remain.
    /// - Throws: An error when the import cannot be saved. Inserted rows are then removed again.
    public static func apply(
        document: BankImportDocument,
        to destination: BankImportDestination,
        currentBalanceCents: Int? = nil,
        detectDuplicates: Bool = true,
        context: ModelContext
    ) throws -> BankImportResult {
        if document.tradeRepublic != nil {
            PortfolioConsolidation.consolidate(context: context)
        }
        let accounts = try context.fetch(FetchDescriptor<Account>())
        var run = ImportRun(
            entries: try context.fetch(FetchDescriptor<LedgerEntry>()),
            holdings: try context.fetch(FetchDescriptor<PortfolioHolding>())
        )
        // A PayPal export always goes to the PayPal account, whatever was picked.
        let target = document.isPayPal ? .account(PayPalAccount.ensure(context: context).id) : destination
        let checking = try checkingAccount(for: document, destination: target, accounts: try context.fetch(FetchDescriptor<Account>()), context: context)
        let portfolio = portfolioAccount(for: checking.account, document: document, context: context)
        let known = accounts + checking.created
        let carried = prepareRun(
            document, checkingID: checking.account.id, portfolioID: portfolio?.account.id,
            current: currentBalanceCents, accounts: accounts, run: &run, context: context
        )
        ingestRows(
            document, checking: checking.account, portfolio: portfolio?.account, accounts: known,
            detectDuplicates: detectDuplicates, run: &run, context: context
        )
        completeRun(document, checking: checking.account, portfolio: portfolio?.account, accounts: known, run: &run, context: context)
        let fitted = document.tradeRepublic == nil
            ? fitBalance(of: checking.account, current: currentBalanceCents, run: &run, context: context)
            : false
        try saveOrUndo(
            run, created: checking.created + (portfolio?.created ?? []),
            markingCursorOf: fitted ? checking.account.id : nil, current: currentBalanceCents, context: context
        )
        noteImport(document, checkingID: checking.account.id)
        let assigned = followUp(run, carried: carried, context: context)
        return run.result(
            checking: checking.account, createdSeparate: checking.createdSeparate,
            portfolioID: portfolio?.account.id, assigned: assigned
        )
    }

    /// Removes the Home reminder to import for the account the statement went to; a Trade Republic
    /// statement removes every Trade Republic reminder, like a sync does.
    static func noteImport(_ document: BankImportDocument, checkingID: UUID) {
        ImportReminders.recordImport(accountID: checkingID)
        if document.tradeRepublic != nil { ImportReminders.recordTradeRepublicSync() }
    }

    /// Prepares an import: replaces the previous Trade Republic statement, adds the opening
    /// balance, and remembers the rows already known.
    ///
    /// - Returns: The person's choices kept from rebuilt bookings, by import fingerprint.
    static func prepareRun(
        _ document: BankImportDocument, checkingID: UUID, portfolioID: UUID?, current: Int?,
        accounts: [Account], run: inout ImportRun, context: ModelContext
    ) -> [String: ImportCarryOver.Kept] {
        var carried: [String: ImportCarryOver.Kept] = [:]
        if document.tradeRepublic != nil {
            carried = replacePreviousStatement(
                on: checkingID, portfolioID: portfolioID, entries: &run.entries, holdings: &run.holdings, context: context
            )
        }
        let period = document.tradeRepublic == nil
            ? nil
            : firstMainAccountPeriod(entries: run.entries, accounts: accounts, context: context)
        insertOpeningBalance(document, accountID: checkingID, current: current, period: period, run: &run, context: context)
        run.known = Set(run.entries.compactMap(\.importFingerprint))
        return carried
    }

    /// Books every row of the statement: trades into the depot, cash rows into the checking account.
    static func ingestRows(
        _ document: BankImportDocument, checking: Account, portfolio: Account?, accounts: [Account],
        detectDuplicates: Bool, run: inout ImportRun, context: ModelContext
    ) {
        let duplicates: BankImportDuplicates.Plan? = detectDuplicates && document.tradeRepublic == nil
            ? BankImportDuplicates.plan(rows: document.rows, entries: run.entries, accountID: checking.id)
            : nil
        for row in document.rows {
            if row.trade != nil {
                ingestTradeRow(row, checkingID: checking.id, portfolio: portfolio, run: &run, context: context)
            } else if let entry = ingestCashRow(
                row, checking: checking, accounts: accounts, entries: &run.entries, known: &run.known,
                review: &run.review, detectDuplicates: detectDuplicates, duplicates: duplicates, context: context
            ) {
                run.insertedEntries.append(entry)
                run.selectable.append(row)
                run.entryIDs[row.fingerprint] = entry.id
                run.imported += 1
            }
        }
    }

    /// Moves openings before the new bookings, takes over the statement's IBAN, and finishes the depot.
    static func completeRun(
        _ document: BankImportDocument, checking: Account, portfolio: Account?, accounts: [Account],
        run: inout ImportRun, context: ModelContext
    ) {
        if document.tradeRepublic == nil {
            ImportBalance.moveOpeningsBack(before: run.insertedEntries, accounts: accounts, entries: &run.entries, context: context)
        }
        if checking.iban.isEmpty, let iban = document.tradeRepublic?.iban, !iban.isEmpty {
            checking.iban = iban
        }
        if let portfolio {
            finishPortfolio(portfolio, checkingID: checking.id, rows: document.rows, run: &run, context: context)
        }
    }

    /// Saves the import, or removes everything it inserted and rethrows when saving fails.
    ///
    /// - Parameters:
    ///   - run: The import's working state.
    ///   - created: Accounts the import created.
    ///   - cursorAccountID: The account whose balance was fitted to the entered balance, if any.
    ///   - current: The balance the person entered.
    ///   - context: The database context.
    static func saveOrUndo(
        _ run: ImportRun, created: [Account], markingCursorOf cursorAccountID: UUID?, current: Int?, context: ModelContext
    ) throws {
        do {
            try context.save()
            if let cursorAccountID, let current {
                BankImportCursor.mark(cursorAccountID, currentCents: current)
            }
        } catch {
            run.insertedEntries.forEach(context.delete)
            run.insertedHoldings.forEach(context.delete)
            created.forEach(context.delete)
            throw error
        }
    }

    /// Links own accounts, restores kept choices, and applies the payee rules to the new bookings.
    ///
    /// - Returns: The bookings the payee rules assigned.
    static func followUp(_ run: ImportRun, carried: [String: ImportCarryOver.Kept], context: ModelContext) -> [LedgerEntry] {
        relinkOwnAccounts(context: context)
        ImportCarryOver.restore(carried, into: run.entries + run.insertedEntries, context: context)
        try? context.save()
        // Rebuilt bookings keep the person's choice, so only truly new ones follow the payee rules.
        let assigned = BookingAutoAssign.apply(to: run.insertedEntries.filter { carried[$0.importFingerprint ?? ""] == nil }, context: context)
        if !assigned.isEmpty { try? context.save() }
        AssignmentInbox.add(assigned.map(\.id), source: .bankImport)
        PayPalAccount.pairDebits(context: context)
        FixedCostPriceWatch.warn(about: run.insertedEntries, context: context)
        return assigned
    }

    /// The working state of one import.
    struct ImportRun {
        var entries: [LedgerEntry]
        var holdings: [PortfolioHolding]
        var insertedEntries: [LedgerEntry] = []
        var insertedHoldings: [PortfolioHolding] = []
        var known = Set<String>()
        var entryIDs: [String: UUID] = [:]
        var selectable: [ImportedTransaction] = []
        var imported = 0
        var review = ImportReview()

        /// The outcome shown after the import; open holdings count only when they still hold shares.
        func result(checking: Account, createdSeparate: Bool, portfolioID: UUID?, assigned: [LedgerEntry]) -> BankImportResult {
            BankImportResult(
                importedCount: imported,
                holdingCount: holdings.filter { $0.accountID == portfolioID && $0.quantity > 0.0000005 }.count,
                accountName: checking.name,
                checkingAccountID: checking.id,
                createdSeparateChecking: createdSeparate,
                entryIDs: entryIDs,
                selectableRows: selectable,
                skippedBeforeStart: 0,
                review: review,
                autoAssignedIDs: assigned.map(\.id)
            )
        }
    }

    /// Adds the opening balance that fits the statement, when the account still needs one.
    ///
    /// - Parameters:
    ///   - document: The parsed statement.
    ///   - accountID: The checking account.
    ///   - current: The balance the person entered, if any.
    ///   - period: The first period of a Trade Republic statement.
    ///   - run: The import's working state.
    ///   - context: The database context.
    static func insertOpeningBalance(
        _ document: BankImportDocument,
        accountID: UUID,
        current: Int?,
        period: ForecastPeriod?,
        run: inout ImportRun,
        context: ModelContext
    ) {
        if let opening = checkingOpening(document, accountID: accountID, current: current, entries: run.entries)
            ?? statementStart(document, accountID: accountID, period: period) {
            context.insert(opening)
            run.insertedEntries.append(opening)
            run.entries.append(opening)
        } else if let opening = firstStatementOpening(document, accountID: accountID, entries: run.entries) {
            // Not added to the run's bookings, as before: nothing later in the import looks at it.
            context.insert(opening)
            run.insertedEntries.append(opening)
        }
    }

    /// The opening balance of a bank statement, worked back from the entered balance, when the
    /// account has no correction of its own yet.
    static func checkingOpening(_ document: BankImportDocument, accountID: UUID, current: Int?, entries: [LedgerEntry]) -> LedgerEntry? {
        guard document.tradeRepublic == nil, let current,
              !entries.contains(where: {
                  $0.kind == .adjustment && $0.accountID == accountID && !ImportBalance.isCurrentPin($0, accountID: accountID)
              }),
              let firstDate = document.rows.map(\.date).min() else { return nil }
        let day = Calendar.current.startOfDay(for: firstDate)
        return LedgerEntry(
            date: day,
            title: Strings.General.openingBalance,
            amountCents: ImportBalance.openingCents(current: current, rowAmounts: document.rows.map(\.amountCents)),
            kind: .adjustment,
            accountID: accountID,
            createdAt: day
        )
    }

    /// The start balance of a Trade Republic statement at the first period of the main account.
    static func statementStart(_ document: BankImportDocument, accountID: UUID, period: ForecastPeriod?) -> LedgerEntry? {
        guard let statement = document.tradeRepublic, let period else { return nil }
        return LedgerEntry(
            date: Calendar.current.startOfDay(for: period.start),
            title: Strings.Finance.openingBalance,
            notes: "Typ: Startsaldo",
            amountCents: statementBalance(before: period.start, rows: document.rows, opening: statement.openingBalanceCents),
            kind: .adjustment,
            accountID: accountID,
            importFingerprint: "tr-startsaldo"
        )
    }

    /// The statement's opening balance the day before its first row, for an account without bookings.
    static func firstStatementOpening(_ document: BankImportDocument, accountID: UUID, entries: [LedgerEntry]) -> LedgerEntry? {
        guard let statement = document.tradeRepublic, statement.openingBalanceCents != 0,
              !entries.contains(where: { entryTouches($0, accountID: accountID) }),
              let firstDate = document.rows.map(\.date).min() else { return nil }
        return LedgerEntry(
            date: Calendar.current.date(byAdding: .day, value: -1, to: firstDate) ?? firstDate,
            title: Strings.General.openingBalance,
            amountCents: statement.openingBalanceCents,
            kind: .adjustment,
            accountID: accountID
        )
    }

    /// Books one security trade unless its fingerprint is already known.
    static func ingestTradeRow(
        _ row: ImportedTransaction,
        checkingID: UUID,
        portfolio: Account?,
        run: inout ImportRun,
        context: ModelContext
    ) {
        let fingerprints = [row.fingerprint, row.legacyFingerprint].compactMap { $0 }
        let booked = run.entries.contains { entry in
            entry.importFingerprint.map(fingerprints.contains) ?? false
        }
        guard !booked, run.known.isDisjoint(with: fingerprints) else {
            run.known.formUnion(fingerprints)
            return
        }
        let entry = ledgerEntry(for: row, checkingID: checkingID, portfolioID: portfolio?.id)
        context.insert(entry)
        run.insertedEntries.append(entry)
        run.entries.append(entry)
        if let trade = row.trade, let portfolio {
            apply(
                trade, cashCents: row.amountCents, date: row.date, portfolio: portfolio, context: context,
                holdings: &run.holdings, insertedHoldings: &run.insertedHoldings, ledgerEntryID: entry.id
            )
        }
        run.known.formUnion(fingerprints)
        run.imported += 1
    }

    /// Retires sold-out positions, refreshes average prices, and rebuilds the savings plans.
    static func finishPortfolio(
        _ portfolio: Account,
        checkingID: UUID,
        rows: [ImportedTransaction],
        run: inout ImportRun,
        context: ModelContext
    ) {
        let closed = run.holdings.filter { $0.accountID == portfolio.id && $0.quantity < 0.0000005 }
        closed.forEach { HoldingMaintenance.retire($0, context: context) }
        let closedIDs = Set(closed.map(\.id))
        run.holdings.removeAll { closedIDs.contains($0.id) }
        run.insertedHoldings.removeAll { closedIDs.contains($0.id) }
        for holding in run.holdings where holding.accountID == portfolio.id {
            if let position = HoldingMaintenance.averagePurchaseCents(for: HoldingLotStore.lots(for: holding.id)) {
                holding.purchasePriceCents = position.priceCents
            }
        }
        let plans = SavingsPlanBuilder.build(rows: rows, checkingID: checkingID, portfolioID: portfolio.id, holdings: run.holdings)
        SavingsPlanStore.replace(plans, portfolioID: portfolio.id)
        SavingsPlanFixedCosts.sync(context: context)
    }

    /// Fits the account to the entered balance, or keeps it for after the open questions.
    ///
    /// - Returns: `true` when the balance was fitted now.
    static func fitBalance(
        of account: Account,
        current: Int?,
        run: inout ImportRun,
        context: ModelContext
    ) -> Bool {
        guard let current else { return false }
        guard run.review.isEmpty else {
            run.review.accountID = account.id
            run.review.currentCents = current
            return false
        }
        let knownIDs = Set(run.insertedEntries.map(\.id))
        if let extra = ImportBalance.fitToCurrent(account: account, entries: &run.entries, currentCents: current, context: context),
           !knownIDs.contains(extra.id) {
            run.insertedEntries.append(extra)
        }
        return true
    }

    /// Finds the first period of the main account.
    public static func firstMainAccountPeriod(
        entries: [LedgerEntry],
        accounts: [Account],
        context: ModelContext
    ) -> ForecastPeriod? {
        guard let main = accounts.first(where: \.isMain) else { return nil }
        let dates = entries.compactMap { entry -> Date? in
            guard entryTouches(entry, accountID: main.id) else { return nil }
            return entry.date
        }
        guard let earliest = dates.min() else { return nil }
        let forecasts = (try? context.fetch(FetchDescriptor<IncomeForecast>())) ?? []
        let mode = DashboardPeriodMode(rawValue: AppDefaults.store.string(forKey: "dashboardPeriodMode") ?? "") ?? .calendarMonth
        let primary = mode == .salaryPeriod ? FinancePeriods.primaryForecast(in: forecasts) : nil
        let booked = primary.map { SalaryPaydays.bookedDays(for: $0, entries: entries) } ?? []
        return FinanceService.forecastPeriods(
            primary: primary, earliest: earliest, latest: earliest, bookedPayments: booked
        ).first
    }

    /// Calculates the statement balance before a day.
    static func statementBalance(before day: Date, rows: [ImportedTransaction], opening: Int) -> Int {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: day)
        var saldo = opening
        for row in rows {
            guard let printed = row.statementBalanceCents else { continue }
            if calendar.startOfDay(for: row.date) < start {
                saldo = printed
            }
        }
        return saldo
    }

    /// Finds or creates the checking account of a statement.
    static func checkingAccount(
        for document: BankImportDocument,
        destination: BankImportDestination,
        accounts: [Account],
        context: ModelContext
    ) throws -> (account: Account, created: [Account], createdSeparate: Bool) {
        switch destination {
        case .account(let id):
            guard let account = accounts.first(where: { $0.id == id }) else {
                throw BankImportError.missingAccount
            }
            return (account, [], false)
        case .separateChecking:
            return separateChecking(for: document, accounts: accounts, context: context)
        }
    }

    /// Finds the separate checking account of a statement by IBAN or the name "Trade Republic",
    /// or creates it.
    static func separateChecking(
        for document: BankImportDocument, accounts: [Account], context: ModelContext
    ) -> (account: Account, created: [Account], createdSeparate: Bool) {
        let iban = document.tradeRepublic?.iban ?? ""
        if !iban.isEmpty, let existing = accounts.first(where: {
            $0.kind == .checking && $0.iban.replacingOccurrences(of: " ", with: "").uppercased() == iban
        }) {
            return (existing, [], false)
        }
        if document.tradeRepublic != nil, let named = accounts.first(where: {
            $0.kind == .checking && $0.name.caseInsensitiveCompare("Trade Republic") == .orderedSame
        }) {
            if named.iban.trimmingCharacters(in: .whitespaces).isEmpty, !iban.isEmpty {
                named.iban = iban
            }
            return (named, [], false)
        }
        let account = Account(
            name: document.tradeRepublic == nil ? Strings.Finance.checkingAccount : "Trade Republic",
            kind: .checking,
            isLiquid: true,
            isMain: false,
            iban: iban
        )
        context.insert(account)
        return (account, [account], document.tradeRepublic != nil)
    }

    /// Finds or creates the linked depot.
    static func portfolioAccount(
        for checking: Account,
        document: BankImportDocument,
        context: ModelContext
    ) -> (account: Account, created: [Account])? {
        guard document.tradeRepublic != nil, document.rows.contains(where: { $0.trade != nil }) else { return nil }
        let accounts = (try? context.fetch(FetchDescriptor<Account>())) ?? []
        let portfolios = accounts.filter { $0.kind == .portfolio }
        if let linked = PortfolioLinkStore.portfolioID(for: checking.id),
           let existing = portfolios.first(where: { $0.id == linked }) {
            existing.isLiquid = false
            return (existing, [])
        }
        if portfolios.count == 1, let only = portfolios.first {
            only.isLiquid = false
            PortfolioLinkStore.link(portfolio: only.id, to: checking.id)
            return (only, [])
        }
        let account = Account(name: Strings.General.portfolio, kind: .portfolio, isLiquid: false)
        context.insert(account)
        PortfolioLinkStore.link(portfolio: account.id, to: checking.id)
        return (account, [account])
    }

    /// Removes bookings of an earlier import of the same statement.
    ///
    /// - Returns: The person's assignments of the removed bookings, by fingerprint, for the rebuilt ones.
    static func replacePreviousStatement(
        on checkingID: UUID,
        portfolioID: UUID?,
        entries: inout [LedgerEntry],
        holdings: inout [PortfolioHolding],
        context: ModelContext
    ) -> [String: ImportCarryOver.Kept] {
        let doomed = entries.filter { entry in
            entry.importFingerprint != nil
                && entryTouches(entry, accountID: checkingID)
                && (entry.notes.localizedCaseInsensitiveContains("Typ: ")
                    || entry.notes.localizedCaseInsensitiveContains("Type: "))
        }
        guard !doomed.isEmpty else { return [:] }
        let doomedIDs = Set(doomed.map(\.id))
        // Splits and links stay until the rebuilt bookings take them over (ImportCarryOver.restore).
        let kept = ImportCarryOver.capture(doomed)
        doomed.forEach(context.delete)
        entries.removeAll { doomedIDs.contains($0.id) }
        if let portfolioID {
            resetPortfolio(portfolioID, holdings: &holdings, context: context)
        }
        return kept
    }

    /// Removes a depot's holdings with their side records and savings plans, so the statement can rebuild them.
    static func resetPortfolio(_ portfolioID: UUID, holdings: inout [PortfolioHolding], context: ModelContext) {
        let reset = holdings.filter { $0.accountID == portfolioID }
        for holding in reset {
            ClosedPositionStore.remove(isin: holding.symbol)
            HoldingLotStore.removeAll(for: holding.id)
            HoldingPurchaseDateStore.remove(for: holding.id)
            MarketSymbolStore.remove(for: holding.id)
            PreviousCloseStore.remove(for: holding.id)
            context.delete(holding)
        }
        let resetIDs = Set(reset.map(\.id))
        holdings.removeAll { resetIDs.contains($0.id) }
        SavingsPlanStore.removeAll(portfolioID: portfolioID)
    }

    /// Builds the ledger booking of a row.
    static func ledgerEntry(for row: ImportedTransaction, checkingID: UUID, portfolioID: UUID?) -> LedgerEntry {
        if row.trade != nil, let portfolioID {
            // Money from a sale flows from the depot to checking; a buy flows the other way.
            let incoming = row.amountCents >= 0
            return LedgerEntry(
                date: row.date,
                title: row.title,
                notes: row.notes,
                amountCents: abs(row.amountCents),
                kind: .transfer,
                fromAccountID: incoming ? portfolioID : checkingID,
                toAccountID: incoming ? checkingID : portfolioID,
                importFingerprint: row.fingerprint
            )
        }
        return LedgerEntry(
            date: row.date,
            title: PayPalBookings.title(for: row.title, notes: row.notes),
            notes: row.notes,
            amountCents: row.amountCents,
            kind: row.amountCents < 0 ? .expense : .income,
            accountID: checkingID,
            importFingerprint: row.fingerprint
        )
    }

    /// Applies a security trade to its holding.
    static func apply(
        _ trade: ImportedSecurityTrade,
        cashCents: Int,
        date: Date,
        portfolio: Account,
        context: ModelContext,
        holdings: inout [PortfolioHolding],
        insertedHoldings: inout [PortfolioHolding],
        ledgerEntryID: UUID?
    ) {
        let price = Int((Double(abs(cashCents)) / trade.quantity).rounded())
        let lot = HoldingLot(
            date: date,
            quantity: trade.quantity,
            unitPriceCents: max(price, 0),
            amountCents: cashCents,
            isSale: trade.isSale,
            isSavingsPlan: trade.isSavingsPlan,
            ledgerEntryID: ledgerEntryID
        )
        let held = holdings.first { $0.accountID == portfolio.id && $0.symbol.caseInsensitiveCompare(trade.isin) == .orderedSame }
        if trade.isSale {
            if let held { sell(trade, lot: lot, price: price, from: held) }
        } else if let held {
            buy(trade, lot: lot, price: price, cashCents: cashCents, date: date, into: held)
        } else {
            let holding = openHolding(trade, lot: lot, price: price, date: date, portfolio: portfolio, context: context)
            holdings.append(holding)
            insertedHoldings.append(holding)
        }
    }

    /// Takes sold shares off a holding and keeps the sale price as its current price.
    static func sell(_ trade: ImportedSecurityTrade, lot: HoldingLot, price: Int, from holding: PortfolioHolding) {
        HoldingLotStore.add(lot, holdingID: holding.id)
        holding.quantity = max(0, holding.quantity - trade.quantity)
        holding.currentPriceCents = max(price, 0)
        holding.updatedAt = FinanceClock.now
    }

    /// Adds bought shares to a holding at the new average purchase price.
    static func buy(
        _ trade: ImportedSecurityTrade, lot: HoldingLot, price: Int, cashCents: Int, date: Date, into holding: PortfolioHolding
    ) {
        let previous = holding.quantity * Double(holding.purchasePriceCents)
        let next = holding.quantity + trade.quantity
        holding.purchasePriceCents = Int(((previous + Double(abs(cashCents))) / next).rounded())
        holding.quantity = next
        holding.currentPriceCents = max(price, 0)
        holding.name = trade.name
        holding.updatedAt = FinanceClock.now
        HoldingLotStore.add(lot, holdingID: holding.id)
        rememberPurchase(date, holdingID: holding.id)
    }

    /// Opens a new holding for the first buy of a security.
    static func openHolding(
        _ trade: ImportedSecurityTrade, lot: HoldingLot, price: Int, date: Date, portfolio: Account, context: ModelContext
    ) -> PortfolioHolding {
        let holding = PortfolioHolding(
            accountID: portfolio.id,
            name: trade.name,
            symbol: trade.isin,
            quantity: trade.quantity,
            purchasePriceCents: max(price, 0),
            currentPriceCents: max(price, 0),
            updatedAt: date
        )
        context.insert(holding)
        HoldingLotStore.add(lot, holdingID: holding.id)
        HoldingPurchaseDateStore.set(date, for: holding.id)
        return holding
    }

    /// Keeps the earliest purchase date of a holding.
    static func rememberPurchase(_ date: Date, holdingID: UUID) {
        if let existing = HoldingPurchaseDateStore.date(for: holdingID), existing <= date { return }
        HoldingPurchaseDateStore.set(date, for: holdingID)
    }

    /// Says whether a booking touches the account.
    static func entryTouches(_ entry: LedgerEntry, accountID: UUID) -> Bool {
        entry.accountID == accountID || entry.fromAccountID == accountID || entry.toAccountID == accountID
    }
}
