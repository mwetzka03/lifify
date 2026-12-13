import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// Books a buy or sale.
struct HoldingTradeSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.name) private var accounts: [Account]
    @AppStorage(TradeFeePreference.storageKey) private var defaultFeeCents = TradeFeePreference.defaultCents
    let holding: PortfolioHolding
    let isSale: Bool
    @State private var quantity = ""
    @State private var price = ""
    @State private var fee = ""
    @State private var includeFee = false
    @State private var sellByPercent = false
    @State private var percentText = "100"
    @State private var isTransfer = false
    @State private var date = Date.now
    @State private var checkingAccountID: UUID?
    @State private var depotName = ""
    @State private var validationMessage: String?

    var body: some View {
        NavigationStack {
            AppForm {
                typeFields
                quantityFields
                TextField(L("Kurs", "Price"), text: $price, prompt: Text(isSale ? L("Kurs", "Price") : L("Kurs eingeben", "Enter price")))
                    .keyboardType(.decimalPad)
                if !isTransfer {
                    feeFields
                }
                AppDateField(title: L("Datum", "Date"), selection: $date)
                accountFields
                if let validationMessage {
                    Text(validationMessage).foregroundStyle(.red)
                }
            }
            .appGlassList()
            .navigationTitle(isSale ? L("Verkaufen", "Sell") : L("Nachkaufen", "Buy more"))
            .navigationBarTitleDisplayMode(.inline)
            .onAppear(perform: prefill)
            .onChange(of: includeFee) {
                guard includeFee, fee.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                fee = TradeFeePreference.editString(cents: defaultFeeCents)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("Abbrechen", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(L("Buchen", "Book")) { save() } }
            }
        }
    }

    /// Purchase or transfer for a buy; quantity or percent for a sale.
    @ViewBuilder
    private var typeFields: some View {
        if !isSale {
            Picker(L("Art", "Type"), selection: $isTransfer) {
                Text(L("Kauf", "Purchase")).tag(false)
                Text(L("Übertrag", "Transfer")).tag(true)
            }
            .pickerStyle(.segmented)
            if isTransfer {
                Text(L("Ohne Abbuchung vom Girokonto.", "No debit from the checking account."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } else {
            Picker(L("Menge", "Amount"), selection: $sellByPercent) {
                Text(L("Stückzahl", "Quantity")).tag(false)
                Text(L("Prozent", "Percent")).tag(true)
            }
            .pickerStyle(.segmented)
        }
    }

    /// The shares to trade, or for a sale by percent the percent with quick choices.
    @ViewBuilder
    private var quantityFields: some View {
        if isSale && sellByPercent {
            TextField(L("Prozent", "Percent"), text: $percentText).keyboardType(.decimalPad)
            HStack {
                ForEach([25, 50, 75, 100], id: \.self) { value in
                    Button("\(value) %") { percentText = "\(value)" }
                        .buttonStyle(.bordered)
                }
            }
            Text(L("Das sind \(sharePreview) Stück.", "That is \(sharePreview) shares."))
                .font(.caption)
                .foregroundStyle(.secondary)
        } else {
            TextField(L("Stückzahl", "Quantity"), text: $quantity).keyboardType(.decimalPad)
        }
    }

    /// The switch and amount of a one-time fee.
    @ViewBuilder
    private var feeFields: some View {
        Toggle(L("Gebühr", "Fee"), isOn: $includeFee)
        if includeFee {
            TextField(L("Gebühr", "Fee"), text: $fee).keyboardType(.decimalPad)
                .infoAccessory(L(
                    "Die Gebühr gilt einmal für diese Buchung, unabhängig von der Stückzahl, und wird mit dem Kauf oder Verkauf vom Girokonto gebucht. Den Vorschlag stellst du unter Einstellungen › Finanzen › Depot ein.",
                    "The fee applies once to this booking, regardless of quantity, and is booked with the buy or sale on the checking account. Set the suggestion under Settings › Finance › Portfolio."
                ))
        }
    }

    /// The checking account that pays or receives, and the depot name when there is no depot yet.
    @ViewBuilder
    private var accountFields: some View {
        if let linked = preferredCheckingAccount, portfolioAccount != nil, !portfolioNeedsLink {
            LabeledContent(L("Girokonto", "Checking account"), value: linked.name)
        } else if !isTransfer || portfolioAccount == nil || portfolioNeedsLink {
            checkingPicker
        }
        if portfolioAccount == nil {
            Text(L(
                "Für die Buchung wird ein nicht liquides Depotkonto angelegt.",
                "A non-liquid portfolio account is created for this booking."
            ))
            .font(.caption)
            .foregroundStyle(.secondary)
            TextField(L("Depotname", "Portfolio name"), text: $depotName)
        }
    }

    /// Picks the checking account that stays with the depot.
    @ViewBuilder
    private var checkingPicker: some View {
        if checkingAccounts.isEmpty {
            Text(L("Lege zuerst ein Girokonto an.", "Create a checking account first."))
                .foregroundStyle(.secondary)
        } else {
            Picker(selection: $checkingAccountID) {
                ForEach(checkingAccounts) { Text($0.name).tag(Optional($0.id)) }
            } label: {
                SettingLabel(title: L("Girokonto", "Checking account"), detail: L(
                    "Auf dieses Girokonto fließt der Verkaufserlös. Es bleibt mit dem Depot verknüpft; ein zweites Depot bekommt ein eigenes.",
                    "The sale proceeds go to this checking account. It stays linked to the portfolio; a second portfolio gets its own."
                ))
            }
        }
    }

    /// Fills the sale price, the checking account, and the depot name.
    private func prefill() {
        if isSale, price.isEmpty {
            price = String(format: "%.2f", Double(holding.currentPriceCents) / 100)
        }
        if checkingAccountID == nil { checkingAccountID = preferredCheckingAccount?.id }
        if depotName.isEmpty { depotName = L("Depot", "Portfolio") }
    }

    /// The checking accounts.
    private var checkingAccounts: [Account] {
        accounts.filter { $0.kind == .checking }
    }

    /// The checking account linked to the depot, else the one used for trades, else the first.
    private var preferredCheckingAccount: Account? {
        if let portfolio = portfolioAccount,
           let linked = PortfolioLinkStore.checkingID(for: portfolio.id),
           let match = checkingAccounts.first(where: { $0.id == linked }) {
            return match
        }
        if let id = TradeAccountPreference.accountID(),
           let match = checkingAccounts.first(where: { $0.id == id }) {
            return match
        }
        return checkingAccounts.first
    }

    /// Says whether the depot is missing or has no linked checking account.
    private var portfolioNeedsLink: Bool {
        guard let portfolio = portfolioAccount else { return true }
        return PortfolioLinkStore.checkingID(for: portfolio.id) == nil
    }

    /// The shares a sale by percent sells.
    private var sharePreview: String {
        let percent = Double(percentText.replacingOccurrences(of: ",", with: ".")) ?? 0
        return max(0, holding.quantity * percent / 100).formatted()
    }

    /// The position's depot, else the first depot.
    private var portfolioAccount: Account? {
        if let id = holding.accountID, let match = accounts.first(where: { $0.id == id && $0.kind == .portfolio }) {
            return match
        }
        return accounts.first { $0.kind == .portfolio }
    }

    /// The checked amounts of a trade.
    private struct TradeInput {
        let count: Double
        let priceCents: Int
        let feeCents: Int
        let sharesValue: Int
    }

    /// Saves the trade with its booking.
    private func save() {
        guard let input = validatedInput(), let portfolio = linkedPortfolio() else { return }
        let appliedFee = isTransfer ? 0 : input.feeCents
        var lot = HoldingLot(
            date: date,
            quantity: input.count,
            unitPriceCents: input.priceCents,
            amountCents: isSale ? input.sharesValue - appliedFee : -(input.sharesValue + appliedFee),
            isSale: isSale,
            isSavingsPlan: false
        )
        if isSale {
            lot.ledgerEntryID = bookSale(input, fee: appliedFee, portfolio: portfolio)
        } else {
            bookPurchase(input, fee: appliedFee, portfolio: portfolio)
        }
        HoldingLotStore.add(lot, holdingID: holding.id)
        holding.accountID = portfolio.id
        holding.updatedAt = .now
        try? context.save()
        dismiss()
    }

    /// The number of shares the form names: typed, or a percent of the holding.
    ///
    /// - Returns: The shares, 0 when unreadable, or `nil` after showing that the percent is out of range.
    private func enteredCount() -> Double? {
        guard isSale && sellByPercent else {
            return Double(quantity.replacingOccurrences(of: ",", with: ".")) ?? 0
        }
        let percent = Double(percentText.replacingOccurrences(of: ",", with: ".")) ?? -1
        guard percent > 0, percent <= 100 else {
            validationMessage = L("Bitte einen Prozentwert zwischen 0 und 100 eingeben.", "Enter a percentage between 0 and 100.")
            return nil
        }
        return percent >= 99.995 ? holding.quantity : holding.quantity * percent / 100
    }

    /// Checks shares, price, fee, and the checking account; on a problem it shows the message.
    private func validatedInput() -> TradeInput? {
        guard let count = enteredCount() else { return nil }
        guard count > 0, let priceCents = Money.cents(from: price), priceCents > 0 else {
            validationMessage = L("Bitte Stückzahl und Kurs prüfen.", "Check the quantity and price.")
            return nil
        }
        if isSale, count > holding.quantity {
            validationMessage = L("Du kannst nicht mehr verkaufen, als im Depot liegt.", "You cannot sell more than the holding contains.")
            return nil
        }
        let feeCents = resolvedFeeCents
        guard feeCents >= 0 else {
            validationMessage = L("Bitte die Gebühr prüfen.", "Check the fee.")
            return nil
        }
        let sharesValue = Int((count * Double(abs(priceCents))).rounded())
        if !isTransfer, isSale, feeCents > sharesValue {
            validationMessage = L("Die Gebühr ist höher als der Verkaufserlös.", "The fee is higher than the sale proceeds.")
            return nil
        }
        if !isTransfer, checkingAccountID == nil {
            validationMessage = L("Bitte ein Girokonto auswählen.", "Select a checking account.")
            return nil
        }
        return TradeInput(count: count, priceCents: priceCents, feeCents: feeCents, sharesValue: sharesValue)
    }

    /// The depot with its checking account: an existing link wins, otherwise the chosen account is
    /// linked. A depot created here is removed again when no checking account is chosen.
    private func linkedPortfolio() -> Account? {
        let portfolio: Account
        var createdPortfolio: Account?
        if let existing = portfolioAccount {
            portfolio = existing
        } else {
            let trimmed = depotName.trimmingCharacters(in: .whitespacesAndNewlines)
            portfolio = Account(name: trimmed.isEmpty ? L("Depot", "Portfolio") : trimmed, kind: .portfolio, isLiquid: false)
            context.insert(portfolio)
            createdPortfolio = portfolio
        }
        if let linked = PortfolioLinkStore.checkingID(for: portfolio.id) {
            checkingAccountID = linked
            return portfolio
        }
        guard let checkingAccountID else {
            if let createdPortfolio { context.delete(createdPortfolio) }
            validationMessage = L(
                "Ein Depot muss mit einem Girokonto verknüpft sein.",
                "A portfolio must be linked to a checking account."
            )
            return nil
        }
        PortfolioLinkStore.link(portfolio: portfolio.id, to: checkingAccountID)
        return portfolio
    }

    /// Takes the sold shares off the holding and books the proceeds to checking.
    ///
    /// - Returns: The id of the booking, if one was made.
    private func bookSale(_ input: TradeInput, fee: Int, portfolio: Account) -> UUID? {
        holding.quantity -= input.count
        guard let checkingAccountID else { return nil }
        let entry = LedgerEntry(
            date: date,
            title: "\(L("Verkauf", "Sell")): \(holding.name)",
            notes: feeNote(fee),
            amountCents: input.sharesValue - fee,
            kind: .transfer,
            fromAccountID: portfolio.id,
            toAccountID: checkingAccountID
        )
        context.insert(entry)
        return entry.id
    }

    /// Adds the bought shares at the new average price and, unless it is a transfer, books the cost.
    private func bookPurchase(_ input: TradeInput, fee: Int, portfolio: Account) {
        let addedCost = input.sharesValue + fee
        let previousValue = holding.quantity * Double(holding.purchasePriceCents)
        let nextQuantity = holding.quantity + input.count
        holding.purchasePriceCents = Int(((previousValue + Double(addedCost)) / nextQuantity).rounded())
        holding.quantity = nextQuantity
        if !isTransfer, let checkingAccountID {
            context.insert(LedgerEntry(
                date: date,
                title: "\(L("Kauf", "Buy")): \(holding.name)",
                notes: feeNote(fee),
                amountCents: addedCost,
                kind: .transfer,
                fromAccountID: checkingAccountID,
                toAccountID: portfolio.id
            ))
        }
    }

    /// The fee in cents: 0 without a fee, -1 when the entry cannot be read.
    private var resolvedFeeCents: Int {
        if isTransfer || !includeFee { return 0 }
        let trimmed = fee.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return 0 }
        return Money.cents(from: trimmed) ?? -1
    }

    /// Describes the fee.
    private func feeNote(_ cents: Int) -> String {
        guard cents > 0 else { return "" }
        return "\(L("Gebühr", "Fee")): \(Money.string(cents: cents))"
    }
}
