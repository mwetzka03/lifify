import SwiftUI
import LififyCore

/// The categories a booking is shown under.
public enum BookingCategory: String, CaseIterable, Identifiable {
    case income
    case interest
    case dividend
    case cashback
    case portfolioGift
    case expense
    case refund
    case portfolioBuy
    case portfolioSale
    case savingsPlan
    case transfer
    case adjustment

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .income: Strings.General.income
        case .interest: Strings.Finance.interest
        case .dividend: Strings.Finance.dividend2
        case .cashback: "Cashback"
        case .portfolioGift: Strings.Finance.portfolioGift
        case .expense: Strings.General.expense
        case .refund: Strings.Finance.refund
        case .portfolioBuy: Strings.Finance.portfolioBuy
        case .portfolioSale: Strings.Finance.portfolioSale
        case .savingsPlan: Strings.Finance.savingsPlan
        case .transfer: Strings.General.transfer
        case .adjustment: Strings.General.balanceAdjustment
        }
    }

    public var systemImage: String {
        switch self {
        case .income: "banknote"
        case .interest: "percent"
        case .dividend: "chart.pie"
        case .cashback: "giftcard"
        case .portfolioGift: "gift"
        case .expense: "cart"
        case .refund: "arrow.uturn.backward.circle"
        case .portfolioBuy: "chart.line.uptrend.xyaxis"
        case .portfolioSale: "chart.line.downtrend.xyaxis"
        case .savingsPlan: "repeat.circle"
        case .transfer: "arrow.left.arrow.right"
        case .adjustment: "equal.circle"
        }
    }

    public var usesTwoAccounts: Bool {
        switch self {
        case .portfolioBuy, .portfolioSale, .savingsPlan, .transfer: true
        case .income, .interest, .dividend, .cashback, .portfolioGift, .expense, .refund, .adjustment: false
        }
    }

    public var storedKind: LedgerKind {
        switch self {
        case .income, .interest, .dividend, .cashback, .portfolioGift, .refund: .income
        case .expense: .expense
        case .adjustment: .adjustment
        case .portfolioBuy, .portfolioSale, .savingsPlan, .transfer: .transfer
        }
    }

    /// Categories offered by the manual booking picker.
    public static var manualChoices: [BookingCategory] {
        allCases.filter(\.allowsManualEntry)
    }

    /// Depot buys, sales, and savings plans are created from the holding or plan, not the booking form.
    public var allowsManualEntry: Bool {
        switch self {
        case .portfolioBuy, .portfolioSale, .savingsPlan: false
        case .income, .interest, .dividend, .cashback, .portfolioGift, .expense, .refund, .transfer, .adjustment: true
        }
    }
}

/// The view a booking appears in, which decides its sign.
public enum BookingScope {
    case combined
    case account
    case depot
}

/// The colors and difference line of a booking.
public struct BookingPaint {
    public var iconColor: Color
    public var amountColor: Color
    public var differenceCents: Int?

    public init(iconColor: Color, amountColor: Color, differenceCents: Int? = nil) {
        self.iconColor = iconColor
        self.amountColor = amountColor
        self.differenceCents = differenceCents
    }
}

/// Classifies bookings and prepares how they are shown.
@MainActor
public enum BookingClassification {
    /// Determines the category of a booking from its kind, accounts, and notes.
    public static func category(
        of entry: LedgerEntry,
        accounts: [Account],
        viewedAccountID: UUID?
    ) -> BookingCategory {
        if entry.kind == .adjustment { return .adjustment }
        if isSavingsPlan(entry) { return .savingsPlan }
        if isRefund(entry) { return .refund }
        let portfolios = Set(accounts.filter { $0.kind == .portfolio }.map(\.id))
        if isPortfolioSale(entry, portfolios: portfolios) { return .portfolioSale }
        if isPortfolioBuy(entry, portfolios: portfolios) { return .portfolioBuy }
        if isDividend(entry) { return .dividend }
        if isInterest(entry) { return .interest }
        if isCashback(entry) { return .cashback }
        if isPortfolioGift(entry) { return .portfolioGift }
        switch entry.kind {
        case .income:
            return .income
        case .expense:
            return .expense
        case .transfer:
            guard let viewedAccountID else { return .transfer }
            if entry.fromAccountID == viewedAccountID { return .expense }
            if entry.toAccountID == viewedAccountID { return .income }
            return .transfer
        case .adjustment:
            return .adjustment
        }
    }

    /// Returns the amount with the sign that fits the viewed account.
    public static func signedAmount(
        of entry: LedgerEntry,
        category: BookingCategory,
        viewedAccountID: UUID?
    ) -> Int {
        let amount = abs(entry.amountCents)
        switch category {
        case .expense:
            return -amount
        case .income, .interest, .dividend, .cashback, .portfolioGift, .refund:
            return amount
        case .adjustment:
            return entry.amountCents
        case .portfolioBuy, .savingsPlan:
            if let viewedAccountID {
                if entry.fromAccountID == viewedAccountID { return -amount }
                if entry.toAccountID == viewedAccountID { return amount }
            }
            return -amount
        case .portfolioSale:
            if let viewedAccountID {
                if entry.toAccountID == viewedAccountID { return amount }
                if entry.fromAccountID == viewedAccountID { return -amount }
            }
            return amount
        case .transfer:
            guard let viewedAccountID else { return amount }
            if entry.fromAccountID == viewedAccountID { return -amount }
            if entry.toAccountID == viewedAccountID { return amount }
            return amount
        }
    }

    /// Returns the amount color of a category.
    public static func amountColor(category: BookingCategory, signed: Int) -> Color {
        paint(category: category, signed: signed, scope: .combined).amountColor
    }

    /// Returns the colors of a booking in a view and the difference line it keeps.
    public static func paint(
        category: BookingCategory,
        signed: Int,
        scope: BookingScope,
        differenceCents: Int? = nil
    ) -> BookingPaint {
        switch category {
        case .portfolioBuy, .savingsPlan:
            let color: Color
            switch scope {
            case .account: color = .red
            case .depot: color = .green
            case .combined: color = .primary
            }
            return BookingPaint(iconColor: color, amountColor: color, differenceCents: nil)
        case .portfolioSale:
            let color: Color
            switch scope {
            case .account: color = .green
            case .depot: color = .red
            case .combined: color = .primary
            }
            return BookingPaint(iconColor: color, amountColor: color, differenceCents: differenceCents)
        case .income:
            // A derivative sale is booked as income and carries its sale result.
            return BookingPaint(iconColor: .primary, amountColor: signedColor(signed), differenceCents: differenceCents)
        case .interest, .dividend, .cashback, .portfolioGift:
            return BookingPaint(iconColor: .primary, amountColor: signedColor(signed), differenceCents: nil)
        case .expense:
            return BookingPaint(iconColor: .primary, amountColor: signed < 0 ? .red : .primary, differenceCents: differenceCents)
        case .refund, .transfer, .adjustment:
            return BookingPaint(iconColor: .primary, amountColor: .primary, differenceCents: nil)
        }
    }

    /// Adjusts the shown amount for the depot view.
    public static func displayedAmount(_ signed: Int, category: BookingCategory, scope: BookingScope) -> Int {
        guard scope == .depot else { return signed }
        switch category {
        case .portfolioBuy, .savingsPlan:
            return abs(signed)
        case .portfolioSale:
            return -abs(signed)
        case .income, .interest, .dividend, .cashback, .portfolioGift, .expense, .refund, .transfer, .adjustment:
            return signed
        }
    }

    /// Returns the color of a difference.
    public static func differenceColor(_ cents: Int) -> Color {
        signedColor(cents)
    }

    /// Green for gains, red for losses.
    private static func signedColor(_ cents: Int) -> Color {
        if cents > 0 { return .green }
        if cents < 0 { return .red }
        return .primary
    }

    /// Says whether the booking is a refund.
    public static func isRefund(_ entry: LedgerEntry) -> Bool {
        if RefundLinkStore.isRefund(entry.id) { return true }
        let notes = folded(entry.notes)
        return notes.contains("typ: ruckerstattung")
            || notes.contains("type: ruckerstattung")
            || notes.contains("typ: rueckerstattung")
            || notes.contains("type: refund")
            || notes.contains("typ: refund")
    }

    /// Says whether the transfer is a savings plan execution.
    public static func isSavingsPlan(_ entry: LedgerEntry) -> Bool {
        guard entry.kind == .transfer else { return false }
        if entry.title.hasPrefix("Sparplan:") || entry.title.hasPrefix("Savings plan:") { return true }
        let notes = folded(entry.notes)
        return notes.contains("typ: sparplan") || notes.contains("type: savings plan")
    }

    /// Prepares a title for a chosen category.
    public static func preparedTitle(_ raw: String, for category: BookingCategory) -> String {
        let stripped = stripPrefixes(raw.trimmingCharacters(in: .whitespacesAndNewlines))
        switch category {
        case .savingsPlan:
            return "Sparplan: \(stripped)"
        case .portfolioBuy:
            return "Kauf: \(stripped)"
        case .portfolioSale:
            return "Verkauf: \(stripped)"
        case .cashback:
            return "Cashback: \(stripped)"
        case .portfolioGift:
            return "\(Strings.Finance.portfolioGift): \(stripped)"
        case .income, .interest, .dividend, .expense, .refund, .transfer, .adjustment:
            return stripped
        }
    }

    /// Prepares the notes for a chosen category.
    public static func preparedNotes(_ notes: String, for category: BookingCategory) -> String {
        switch category {
        case .interest:
            return replacingType(notes, with: "Zinsen")
        case .dividend:
            return replacingType(notes, with: "Ertrag")
        case .cashback:
            return replacingType(notes, with: "Cashback")
        case .portfolioGift:
            return replacingType(notes, with: "Depotgeschenk")
        case .savingsPlan:
            return replacingType(notes, with: "Sparplan")
        case .refund:
            return replacingType(notes, with: "Rückerstattung")
        case .income, .expense, .transfer, .portfolioBuy, .portfolioSale, .adjustment:
            return removingTypeValues(notes, values: [
                "zinsen", "ertrag", "sparplan", "interest", "dividend",
                "rückerstattung", "ruckerstattung", "refund"
            ])
        }
    }

    /// Says whether the transfer buys securities.
    private static func isPortfolioBuy(_ entry: LedgerEntry, portfolios: Set<UUID>) -> Bool {
        guard entry.kind == .transfer, !isSavingsPlan(entry) else { return false }
        if let to = entry.toAccountID, portfolios.contains(to) {
            if let from = entry.fromAccountID, portfolios.contains(from) { return false }
            return true
        }
        return hasPrefix(entry.title, ["Kauf:", "Purchase:", "Buy:"])
    }

    /// Says whether the transfer sells securities.
    private static func isPortfolioSale(_ entry: LedgerEntry, portfolios: Set<UUID>) -> Bool {
        guard entry.kind == .transfer, !isSavingsPlan(entry) else { return false }
        if let from = entry.fromAccountID, portfolios.contains(from) {
            if let to = entry.toAccountID, portfolios.contains(to) { return false }
            return true
        }
        return hasPrefix(entry.title, ["Verkauf:", "Sale:", "Sell:"])
    }

    /// Says whether the income is a dividend.
    private static func isDividend(_ entry: LedgerEntry) -> Bool {
        guard entry.kind == .income else { return false }
        let notes = folded(entry.notes)
        return notes.contains("typ: ertrag")
            || notes.contains("type: ertrag")
            || notes.contains("type: dividend")
    }

    /// Says whether the income is interest.
    private static func isInterest(_ entry: LedgerEntry) -> Bool {
        guard entry.kind == .income else { return false }
        let notes = folded(entry.notes)
        return notes.contains("typ: zinsen")
            || notes.contains("type: zinsen")
            || notes.contains("type: interest")
    }

    /// Says whether the income is a cashback.
    private static func isCashback(_ entry: LedgerEntry) -> Bool {
        guard entry.kind == .income else { return false }
        let notes = folded(entry.notes)
        return notes.contains("typ: cashback") || notes.contains("type: cashback")
    }

    /// Says whether the income is a gift of shares.
    private static func isPortfolioGift(_ entry: LedgerEntry) -> Bool {
        guard entry.kind == .income else { return false }
        let notes = folded(entry.notes)
        return notes.contains("typ: depotgeschenk") || notes.contains("type: portfolio gift")
    }

    /// Says whether the title starts with one of the prefixes.
    private static func hasPrefix(_ title: String, _ prefixes: [String]) -> Bool {
        prefixes.contains { title.hasPrefix($0) }
    }

    /// Removes known category prefixes from a title.
    private static func stripPrefixes(_ title: String) -> String {
        let prefixes = [
            "Sparplan: ", "Savings plan: ",
            "Kauf: ", "Purchase: ", "Buy: ",
            "Verkauf: ", "Sale: ", "Sell: ",
            "Cashback: ", "Depotgeschenk: ", "Portfolio gift: "
        ]
        for prefix in prefixes where title.hasPrefix(prefix) {
            return String(title.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return title
    }

    /// Replaces the type line in the notes.
    private static func replacingType(_ notes: String, with value: String) -> String {
        var lines = notes.components(separatedBy: .newlines).filter { !isTypeLine($0) }
        lines.insert("Typ: \(value)", at: 0)
        return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Removes type lines with the given values.
    private static func removingTypeValues(_ notes: String, values: [String]) -> String {
        notes.components(separatedBy: .newlines)
            .filter { line in
                guard isTypeLine(line) else { return true }
                return !values.contains(typeValue(line))
            }
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Says whether a notes line states the type.
    private static func isTypeLine(_ line: String) -> Bool {
        let label = line.split(separator: ":", maxSplits: 1).first?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() ?? ""
        return label == "typ" || label == "type"
    }

    /// Returns the value of a type line.
    private static func typeValue(_ line: String) -> String {
        let value = line.split(separator: ":", maxSplits: 1).dropFirst().first ?? ""
        return value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// Folds case and accents for comparison.
    private static func folded(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
    }
}
