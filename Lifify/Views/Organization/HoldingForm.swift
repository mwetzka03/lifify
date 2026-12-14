import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// Creates or edits a position.
struct HoldingForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.name) private var accounts: [Account]
    private let existing: PortfolioHolding?
    @State private var accountID: UUID?
    @State private var name: String
    @State private var symbol: String
    @State private var quantity: String
    @State private var purchasePrice: String
    @State private var currentPrice: String
    @State private var validationMessage: String?
    @State private var suggestions: [StockSuggestion] = []
    @State private var selectedSuggestion: StockSuggestion?
    @State private var isSearching = false
    @State private var depotName = ""
    @State private var bookPurchase = false
    @State private var checkingAccountID: UUID?

    init(holding: PortfolioHolding?, preferredAccountID: UUID? = nil) {
        existing = holding
        _accountID = State(initialValue: holding?.accountID ?? preferredAccountID)
        _name = State(initialValue: holding?.name ?? "")
        _symbol = State(initialValue: holding?.symbol ?? "")
        _quantity = State(initialValue: holding.map { String($0.quantity) } ?? "")
        _purchasePrice = State(initialValue: holding.map { String(format: "%.2f", Double($0.purchasePriceCents) / 100) } ?? "")
        _currentPrice = State(initialValue: holding.map { String(format: "%.2f", Double($0.currentPriceCents) / 100) } ?? "")
        _selectedSuggestion = State(initialValue: holding.map {
            StockSuggestion(
                symbol: MarketSymbolStore.symbol(for: $0.id) ?? "",
                name: $0.name,
                exchange: ""
            )
        })
    }

    var body: some View {
        NavigationStack {
            AppForm {
                accountFields
                if existing == nil {
                    purchaseFields
                }
                searchFields
                TextField(Strings.Finance.quantity, text: $quantity).keyboardType(.decimalPad)
                TextField(Strings.Finance.purchasePrice, text: $purchasePrice).keyboardType(.decimalPad)
                TextField(Strings.Finance.currentPriceFallback, text: $currentPrice).keyboardType(.decimalPad)
                    .infoAccessory(Strings.Finance.lififyLooksUpTheCurrentPrice)
                if let validationMessage {
                    Text(validationMessage).foregroundStyle(.red)
                }
            }
            .appGlassList()
            .navigationTitle(Strings.Finance.holding)
            .onAppear(perform: prefill)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Strings.General.cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.General.save2, action: save)
                }
            }
        }
    }

    /// The depot account, or the fields that create one, with its linked checking account.
    @ViewBuilder
    private var accountFields: some View {
        if portfolioAccounts.isEmpty {
            TextField(Strings.Finance.portfolioName, text: $depotName)
                .infoAccessory(Strings.Finance.aPositionNeedsAPortfolioAccount)
            checkingPicker(Strings.Finance.linkedCheckingAccount)
        } else {
            Picker(Strings.Finance.portfolioAccount, selection: $accountID) {
                ForEach(portfolioAccounts) { Text($0.name).tag(Optional($0.id)) }
            }
            if selectedPortfolioNeedsLink {
                checkingPicker(Strings.Finance.linkedCheckingAccount)
            }
        }
    }

    /// The switch that debits a new position's purchase from a checking account.
    @ViewBuilder
    private var purchaseFields: some View {
        Toggle(Strings.Finance.debitThePurchaseFromAChecking, isOn: $bookPurchase)
        if bookPurchase && !portfolioAccounts.isEmpty && !selectedPortfolioNeedsLink {
            checkingPicker(Strings.Finance.checkingAccount)
        }
    }

    /// The ISIN, the search, and the securities found for it.
    @ViewBuilder
    private var searchFields: some View {
        TextField("ISIN", text: $symbol)
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled()
            .onChange(of: symbol) {
                suggestions = []
                selectedSuggestion = nil
                name = ""
            }
        Button {
            Task { await search() }
        } label: {
            if isSearching {
                ProgressView()
            } else {
                Label(Strings.Finance.searchStock, systemImage: "magnifyingglass")
            }
        }
        .disabled(isSearching || !MarketDataService.isQuoteable(symbol))
        ForEach(suggestions) { suggestionRow($0) }
        if let selectedSuggestion {
            LabeledContent(
                Strings.Finance.selected,
                value: selectedSuggestion.name
            )
        }
    }

    /// One found security; the chosen one carries a check mark.
    private func suggestionRow(_ suggestion: StockSuggestion) -> some View {
        Button {
            Task { await select(suggestion) }
        } label: {
            HStack {
                VStack(alignment: .leading) {
                    Text(suggestion.name).foregroundStyle(.primary)
                    Text("\(suggestion.symbol) · \(suggestion.exchange)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if selectedSuggestion == suggestion {
                    Image(systemName: "checkmark.circle.fill")
                }
            }
        }
    }

    /// Picks the first depot, the checking account linked to it or used for trades, and a depot name.
    private func prefill() {
        if accountID == nil { accountID = portfolioAccounts.first?.id }
        if checkingAccountID == nil {
            if let accountID, let linked = PortfolioLinkStore.checkingID(for: accountID) {
                checkingAccountID = linked
            } else if let id = TradeAccountPreference.accountID(),
               checkingAccounts.contains(where: { $0.id == id }) {
                checkingAccountID = id
            } else {
                checkingAccountID = checkingAccounts.first?.id
            }
        }
        if depotName.isEmpty { depotName = Strings.General.portfolio }
    }

    /// The checked input of the form.
    private struct HoldingInput {
        let quantity: Double
        let purchaseCents: Int
        let currentCents: Int
        let isin: String
        let suggestion: StockSuggestion
    }

    /// Checks the input; on a problem it shows the message and returns `nil`.
    private func validatedInput() -> HoldingInput? {
        let normalizedISIN = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard let count = Double(quantity.replacingOccurrences(of: ",", with: ".")),
              let purchase = Money.cents(from: purchasePrice),
              !name.isEmpty else {
            validationMessage = Strings.Finance.pleaseCheckAllValues
            return nil
        }
        let unchangedLegacyIdentifier = existing.map {
            $0.symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == normalizedISIN
        } ?? false
        guard MarketDataService.isQuoteable(normalizedISIN) || unchangedLegacyIdentifier else {
            validationMessage = Strings.Finance.enterAValidTwelveCharacterIsin
            return nil
        }
        guard let selectedSuggestion else {
            validationMessage = Strings.Finance.selectAStockFromTheSuggestions
            return nil
        }
        if (portfolioAccounts.isEmpty || selectedPortfolioNeedsLink || bookPurchase), checkingAccountID == nil {
            validationMessage = Strings.Finance.aPortfolioMustBeLinkedTo
            return nil
        }
        let current = Money.cents(from: currentPrice) ?? purchase
        return HoldingInput(quantity: count, purchaseCents: purchase, currentCents: current, isin: normalizedISIN, suggestion: selectedSuggestion)
    }

    /// Saves the position, books a first purchase, and fetches the price in the background.
    private func save() {
        guard let input = validatedInput() else { return }
        let portfolioAccount = resolvedPortfolioAccount()
        if let checkingAccountID, PortfolioLinkStore.checkingID(for: portfolioAccount.id) == nil {
            PortfolioLinkStore.link(portfolio: portfolioAccount.id, to: checkingAccountID)
        }
        let holding = existing ?? PortfolioHolding(
            name: input.suggestion.name, quantity: input.quantity,
            purchasePriceCents: input.purchaseCents, currentPriceCents: input.currentCents
        )
        holding.accountID = portfolioAccount.id
        holding.name = input.suggestion.name
        holding.symbol = input.isin
        holding.quantity = input.quantity
        holding.purchasePriceCents = input.purchaseCents
        holding.currentPriceCents = input.currentCents
        holding.updatedAt = .now
        if existing == nil {
            recordFirstPurchase(of: holding, input: input, portfolioID: portfolioAccount.id)
        }
        if !input.suggestion.symbol.isEmpty {
            MarketSymbolStore.set(input.suggestion.symbol, for: holding.id)
        }
        try? context.save()
        Task { await refreshQuote(of: holding, input: input) }
        dismiss()
    }

    /// Inserts a new position with its purchase lot and, when chosen, the transfer from checking.
    private func recordFirstPurchase(of holding: PortfolioHolding, input: HoldingInput, portfolioID: UUID) {
        context.insert(holding)
        HoldingPurchaseDateStore.set(.now, for: holding.id)
        let cost = Int((input.quantity * Double(abs(input.purchaseCents))).rounded())
        HoldingLotStore.add(
            HoldingLot(
                date: .now,
                quantity: input.quantity,
                unitPriceCents: input.purchaseCents,
                amountCents: -cost,
                isSale: false,
                isSavingsPlan: false
            ),
            holdingID: holding.id
        )
        if bookPurchase, let checkingAccountID {
            context.insert(LedgerEntry(
                date: .now,
                title: "\(Strings.Finance.buy): \(holding.name)",
                amountCents: cost,
                kind: .transfer,
                fromAccountID: checkingAccountID,
                toAccountID: portfolioID
            ))
        }
    }

    /// Fetches the current price of the position; a failure keeps the entered fallback price.
    @MainActor
    private func refreshQuote(of holding: PortfolioHolding, input: HoldingInput) async {
        do {
            let quote: MarketQuote
            if input.suggestion.symbol.isEmpty {
                quote = try await MarketDataService.quote(for: input.isin)
            } else {
                quote = try await MarketDataService.quote(for: input.suggestion)
            }
            holding.currentPriceCents = quote.priceCents
            if let previous = quote.previousCloseCents {
                PreviousCloseStore.set(previous, for: holding.id)
            }
            holding.updatedAt = .now
            try? context.save()
        } catch {
            // Keep the manually entered fallback price.
        }
    }

    /// The depot accounts.
    private var portfolioAccounts: [Account] {
        accounts.filter { $0.kind == .portfolio }
    }

    /// The checking accounts.
    private var checkingAccounts: [Account] {
        accounts.filter { $0.kind == .checking }
    }

    /// Says whether the chosen depot still lacks a linked checking account.
    private var selectedPortfolioNeedsLink: Bool {
        guard let accountID else { return portfolioAccounts.isEmpty }
        return PortfolioLinkStore.checkingID(for: accountID) == nil
    }

    /// Picks a checking account, or asks to create one first.
    @ViewBuilder
    private func checkingPicker(_ title: String) -> some View {
        if checkingAccounts.isEmpty {
            Text(Strings.General.createACheckingAccountFirst)
                .font(.caption)
                .foregroundStyle(.secondary)
        } else {
            Picker(title, selection: $checkingAccountID) {
                ForEach(checkingAccounts) { Text($0.name).tag(Optional($0.id)) }
            }
        }
    }

    /// Finds or creates the depot account.
    private func resolvedPortfolioAccount() -> Account {
        if let accountID, let match = portfolioAccounts.first(where: { $0.id == accountID }) {
            return match
        }
        if let existingAccount = portfolioAccounts.first {
            return existingAccount
        }
        let trimmed = depotName.trimmingCharacters(in: .whitespacesAndNewlines)
        let account = Account(
            name: trimmed.isEmpty ? Strings.General.portfolio : trimmed,
            kind: .portfolio,
            isLiquid: false
        )
        context.insert(account)
        return account
    }

    /// Searches for the entered ISIN.
    @MainActor
    private func search() async {
        isSearching = true
        validationMessage = nil
        defer { isSearching = false }
        do {
            suggestions = try await MarketDataService.suggestions(for: symbol)
            if suggestions.isEmpty {
                validationMessage = Strings.Finance.noMatchingStockFound
            }
        } catch {
            validationMessage = Strings.Finance.theStockSearchFailed
        }
    }

    /// Applies a found security.
    @MainActor
    private func select(_ suggestion: StockSuggestion) async {
        selectedSuggestion = suggestion
        name = suggestion.name
        do {
            let cents = try await MarketDataService.currentPriceCents(for: suggestion)
            currentPrice = String(format: "%.2f", Double(cents) / 100)
        } catch {
            validationMessage = Strings.Finance.theCurrentPriceCouldNotBe
        }
    }
}
