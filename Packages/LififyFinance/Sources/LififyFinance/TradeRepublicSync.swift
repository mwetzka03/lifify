import Foundation
import LififyCore

/// One entry of the Trade Republic timeline.
public struct TradeRepublicActivity: Equatable, Sendable {
    public var id: String
    public var date: Date
    public var title: String
    public var eventType: String
    public var amountCents: Int
    public var isin: String
    public var trade: Bool
    public var status: String
    /// Same label the PDF statement uses: Ertrag, Zinsen, Kartentransaktion, Überweisung, Steuern, Bonus, Empfehlung.
    public var statementType: String = ""
    /// Share count from the timeline row or its detail. Missing means the row must not invent one.
    public var quantity: Double? = nil
    public var savingsPlan: Bool = false

    public var isGrant: Bool { statementType == "Depotgeschenk" }

    public init(id: String, date: Date, title: String, eventType: String, amountCents: Int, isin: String, trade: Bool, status: String, statementType: String = "", quantity: Double? = nil, savingsPlan: Bool = false) {
        self.id = id
        self.date = date
        self.title = title
        self.eventType = eventType
        self.amountCents = amountCents
        self.isin = isin
        self.trade = trade
        self.status = status
        self.statementType = statementType
        self.quantity = quantity
        self.savingsPlan = savingsPlan
    }
}

/// A live savings plan.
public struct TradeRepublicPlan: Equatable, Sendable {
    public var isin: String
    public var name: String
    public var amountCents: Int
    public var interval: String
    public var active: Bool

    public init(isin: String, name: String, amountCents: Int, interval: String, active: Bool) {
        self.isin = isin
        self.name = name
        self.amountCents = amountCents
        self.interval = interval
        self.active = active
    }
}

/// Everything loaded in one session.
public struct TradeRepublicSnapshot: Equatable, Sendable {
    public var positions: [TradeRepublicPosition]
    public var activities: [TradeRepublicActivity]
    public var plans: [TradeRepublicPlan] = []
    /// Live cash on the Trade Republic checking account, from the cash snapshot.
    public var cashCents: Int? = nil

    public init(positions: [TradeRepublicPosition], activities: [TradeRepublicActivity], plans: [TradeRepublicPlan] = [], cashCents: Int? = nil) {
        self.positions = positions
        self.activities = activities
        self.plans = plans
        self.cashCents = cashCents
    }
}

/// Reads the cash balance from a response.
public enum TradeRepublicCash {
    /// Returns the best cash amount in the text.
    public static func cents(from text: String) -> Int? {
        guard let start = text.firstIndex(where: { $0 == "\u{7B}" || $0 == "[" }) else { return nil }
        guard let object = try? JSONSerialization.jsonObject(with: Data(text[start...].utf8)) else { return nil }
        let found = candidates(in: object, path: [])
        return found.max(by: { $0.rank < $1.rank })?.cents
    }

    /// A possible cash amount with its JSON path.
    private struct Candidate {
        var cents: Int
        var rank: Int
    }

    /// Collects possible cash amounts.
    private static func candidates(in object: Any, path: [String]) -> [Candidate] {
        if let row = object as? [String: Any] {
            var found: [Candidate] = []
            if let cents = moneyObject(row) {
                found.append(Candidate(cents: cents, rank: rank(path)))
            }
            for (key, value) in row {
                found.append(contentsOf: candidates(in: value, path: path + [key]))
            }
            return found
        }
        if let list = object as? [Any] {
            return list.flatMap { candidates(in: $0, path: path) }
        }
        if let cents = scalarCents(object), let last = path.last, isMoneyKey(last) {
            return [Candidate(cents: cents, rank: rank(path))]
        }
        return []
    }

    /// Reads a money object.
    private static func moneyObject(_ row: [String: Any]) -> Int? {
        scalarCents(row["value"]) ?? scalarCents(row["amount"])
    }

    /// Says whether a key names money.
    private static func isMoneyKey(_ key: String) -> Bool {
        let folded = key.lowercased()
        return folded == "amount"
            || folded == "value"
            || folded == "cash"
            || folded.contains("balance")
            || folded.contains("cash")
            || folded.contains("total")
            || folded.contains("available")
    }

    /// Total cash beats available cash. Pending or reserved amounts do not.
    private static func rank(_ path: [String]) -> Int {
        let joined = path.joined(separator: ".").lowercased()
        if joined.contains("pending") || joined.contains("reserved") || joined.contains("blocked") || joined.contains("invest") {
            return 0
        }
        if joined.contains("available") { return 2 }
        if joined.contains("total")
            || joined.contains("cashbalance")
            || joined.contains("clearing")
            || (joined.contains("cash") && !joined.contains("available")) {
            return 5
        }
        if path.last?.lowercased() == "cash" { return 5 }
        if path.last?.lowercased() == "amount" || path.last?.lowercased() == "balance" {
            return 4
        }
        return 1
    }

    /// Reads a scalar amount.
    private static func scalarCents(_ value: Any?) -> Int? {
        switch value {
        case let number as Double: return Int((number * 100).rounded())
        case let number as Int: return number * 100
        case let number as NSNumber: return Int((number.doubleValue * 100).rounded())
        case let text as String: return Money.cents(from: text)
        default: return nil
        }
    }
}

/// A stored position compared with the live one.
public struct HeldPosition: Equatable {
    public var symbol: String
    public var name: String
    public var quantity: Double
    public var purchasePriceCents: Int
    public var latestLotDate: Date?

    public init(symbol: String, name: String, quantity: Double, purchasePriceCents: Int, latestLotDate: Date? = nil) {
        self.symbol = symbol
        self.name = name
        self.quantity = quantity
        self.purchasePriceCents = purchasePriceCents
        self.latestLotDate = latestLotDate
    }
}

/// A change to a depot position.
public enum TradeRepublicMove: Equatable {
    case cash(id: String, date: Date, title: String, amountCents: Int, statementType: String)
    case grant(id: String, date: Date, title: String, isin: String, name: String, quantity: Double, amountCents: Int, statementType: String)
    case shares(id: String, date: Date, isin: String, name: String, quantity: Double, unitCents: Int)
    /// A derivative bought on the timeline. Its cash booking already exists, so only the lot is added.
    case derivativeBuy(id: String, date: Date, isin: String, name: String, quantity: Double, unitCents: Int)
    case buy(id: String, date: Date, title: String, isin: String, name: String, quantity: Double, amountCents: Int, savingsPlan: Bool)
    case sale(id: String, date: Date, title: String, isin: String, name: String, quantity: Double, amountCents: Int)
    case drop(isin: String)
}

/// Reads the timeline.
public enum TradeRepublicTimeline {
    /// Reads a page from text.
    public static func read(text: String) -> (items: [TradeRepublicActivity], after: String?) {
        guard let start = text.firstIndex(of: "{") else { return ([], nil) }
        return read(Data(text[start...].utf8))
    }

    /// Reads a page from data.
    public static func read(_ data: Data) -> (items: [TradeRepublicActivity], after: String?) {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return ([], nil) }
        let rows = object["items"] as? [[String: Any]] ?? []
        let cursors = object["cursors"] as? [String: Any]
        let after = (cursors?["after"] as? String) ?? (object["after"] as? String)
        return (rows.compactMap(activity), after)
    }

    public static let openingBalanceFingerprint = "tr-startsaldo"

    /// Builds the fingerprint of an event.
    public static func fingerprint(_ id: String) -> String { "tr-\(id)" }

    /// Says whether a fingerprint comes from a live session.
    public static func isSessionFingerprint(_ value: String?) -> Bool {
        guard let value else { return false }
        return value.hasPrefix("tr-")
    }

    /// Converts one timeline row.
    private static func activity(_ row: [String: Any]) -> TradeRepublicActivity? {
        guard let id = row["id"] as? String, !id.isEmpty else { return nil }
        let status = (row["status"] as? String) ?? ""
        guard isFinished(status) else { return nil }
        guard let date = date(from: (row["timestamp"] as? String) ?? "") else { return nil }
        let amount = cents(row["amount"] as? [String: Any]) ?? 0
        let eventType = (row["eventType"] as? String) ?? ""
        let isin = isin(from: (row["icon"] as? String) ?? "")
        let title = ((row["title"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let subtitle = (row["subtitle"] as? String) ?? ""
        let trade = amount != 0 && isTrade(eventType, isin: isin, title: title)
        let kind = statementType(eventType: eventType, title: title, subtitle: subtitle, isin: isin, amountCents: amount, trade: trade)
        guard amount != 0 || kind == "Cashback" || kind == "Depotgeschenk" || kind == "IPO" || mightBeGrant(eventType) || title.count >= 4 else { return nil }
        var item = TradeRepublicActivity(
            id: id,
            date: date,
            title: title,
            eventType: eventType,
            amountCents: amount,
            isin: isin,
            trade: trade,
            status: status,
            quantity: shareCount(row),
            savingsPlan: isSavingsPlan(eventType)
        )
        item.statementType = kind
        return item
    }

    /// Adds values from an event's detail page.
    public static func enrich(_ item: TradeRepublicActivity, detail text: String) -> TradeRepublicActivity {
        guard let start = text.firstIndex(where: { $0 == "{" || $0 == "[" }),
              let object = try? JSONSerialization.jsonObject(with: Data(text[start...].utf8))
        else { return item }
        var copy = item
        if let symbol = labeledText(in: object, titles: ["isin"]), !symbol.isEmpty, copy.isin.isEmpty {
            copy.isin = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        }
        copy.trade = copy.amountCents != 0 && isTrade(copy.eventType, isin: copy.isin, title: copy.title)
        copy.statementType = statementType(
            eventType: copy.eventType,
            title: copy.title,
            subtitle: "",
            isin: copy.isin,
            amountCents: copy.amountCents,
            trade: copy.trade
        )
        if (copy.trade || copy.isGrant), let shares = transactionShares(in: object) {
            copy.quantity = shares
        }
        if let savings = orderTypeIsSavings(in: object) {
            copy.savingsPlan = savings
        }
        return copy
    }

    /// One compact line per timeline row, including amount-0 gifts the booking parser might skip.
    public static func indexLines(from text: String) -> [String] {
        guard let start = text.firstIndex(of: "{") else { return [] }
        guard let object = try? JSONSerialization.jsonObject(with: Data(text[start...].utf8)) as? [String: Any] else {
            return []
        }
        let rows = object["items"] as? [[String: Any]] ?? []
        return rows.compactMap { row in
            let id = (row["id"] as? String) ?? ""
            guard !id.isEmpty else { return nil }
            let title = ((row["title"] as? String) ?? "")
                .replacingOccurrences(of: "\t", with: " ")
                .replacingOccurrences(of: "\n", with: " ")
            let amount = cents(row["amount"] as? [String: Any]) ?? 0
            return [
                (row["timestamp"] as? String) ?? "",
                (row["eventType"] as? String) ?? "",
                (row["status"] as? String) ?? "",
                "\(amount)",
                isin(from: (row["icon"] as? String) ?? ""),
                title,
                id
            ].joined(separator: "\t")
        }
    }

    /// Reads activities from an index section.
    public static func activities(fromIndex text: String) -> [TradeRepublicActivity] {
        text.split(whereSeparator: \.isNewline).compactMap { line in
            activity(fromIndexLine: String(line))
        }
    }

    /// Says whether the event may be a gift of shares.
    public static func mightBeGrant(_ eventType: String) -> Bool {
        let folded = eventType.uppercased().replacingOccurrences(of: "_", with: "")
        return folded.contains("GIFT")
            || folded.contains("GESCHENK")
            || folded.contains("PERK")
            || folded.contains("WELCOME")
            || folded.contains("VERLOSUNG")
            || folded.contains("GIVEAWAY")
    }

    /// Reads one index line.
    private static func activity(fromIndexLine line: String) -> TradeRepublicActivity? {
        let parts = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        guard parts.count >= 7 else { return nil }
        let status = parts[2]
        guard isFinished(status) else { return nil }
        guard let date = date(from: parts[0]) else { return nil }
        let eventType = parts[1]
        let amount = Int(parts[3]) ?? 0
        let isin = parts[4]
        let title = parts[5]
        let id = parts[6]
        guard !id.isEmpty else { return nil }
        let trade = amount != 0 && isTrade(eventType, isin: isin, title: title)
        let kind = statementType(eventType: eventType, title: title, subtitle: "", isin: isin, amountCents: amount, trade: trade)
        guard amount != 0 || kind == "Cashback" || kind == "Depotgeschenk" || kind == "IPO" || mightBeGrant(eventType) || title.count >= 4 else { return nil }
        var item = TradeRepublicActivity(
            id: id,
            date: date,
            title: title,
            eventType: eventType,
            amountCents: amount,
            isin: isin,
            trade: trade,
            status: status.isEmpty ? "EXECUTED" : status,
            savingsPlan: isSavingsPlan(eventType)
        )
        item.statementType = kind
        return item
    }

    /// Maps an event to a statement type.
    private static func statementType(
        eventType: String,
        title: String,
        subtitle: String,
        isin: String,
        amountCents: Int,
        trade: Bool
    ) -> String {
        let compact = "\(eventType) \(title) \(subtitle)"
            .uppercased()
            .folding(options: .diacriticInsensitive, locale: Locale(identifier: "de_DE"))
            .replacingOccurrences(of: "_", with: "")
        if compact.contains("SAVEBACK") || compact.contains("CASHBACK") { return "Cashback" }
        if compact.contains("PERK"), amountCents != 0 { return "Cashback" }
        // The allocation is the actual buy at the IPO price; the subscription before it only reserves cash.
        if compact.contains("IPOSUBSCRIPTIONALLOCATION") { return trade ? "Handel" : "IPO" }
        if compact.contains("IPOSUBSCRIPTION") { return "IPO" }
        if compact.contains("IPOTRADE") { return "Handel" }
        if compact.contains("IPO") { return "IPO" }
        if isGift(compact) { return "Depotgeschenk" }
        if isDerivative(title) { return "" }
        if trade { return "Handel" }
        if compact.contains("DIVIDEND") || compact.contains("DIVIDENDE") { return "Ertrag" }
        if compact.contains("INTEREST") || compact.contains("ZINS") { return "Zinsen" }
        if compact.contains("TAX") || compact.contains("STEUER") { return "Steuern" }
        if compact.contains("CARD") { return "Kartentransaktion" }
        if compact.contains("BONUS") { return "Bonus" }
        if compact.contains("REFERRAL") || compact.contains("EMPFEHLUNG") { return "Empfehlung" }
        if compact.contains("BANK") || compact.contains("TRANSFER") || compact.contains("UBERWEISUNG") { return "Überweisung" }
        if !isin.isEmpty && amountCents > 0 { return "Ertrag" }
        return ""
    }

    /// Says whether the type is a gift.
    private static func isGift(_ compact: String) -> Bool {
        compact.contains("GIFT")
            || compact.contains("GESCHENK")
            || compact.contains("PERK")
            || compact.contains("WELCOME")
            || compact.contains("VERLOSUNG")
            || compact.contains("GIVEAWAY")
            || compact.contains("GIVE AWAY")
    }

    /// Says whether the event finished.
    private static func isFinished(_ status: String) -> Bool {
        let folded = status.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return folded.isEmpty
            || folded == "EXECUTED"
            || folded == "PROCESSED"
            || folded == "COMPLETED"
    }

    /// Says whether the event is a savings plan.
    private static func isSavingsPlan(_ eventType: String) -> Bool {
        let folded = eventType.uppercased().replacingOccurrences(of: "_", with: "")
        return folded.contains("SAVINGSPLAN") || folded.contains("SAVINGPLAN")
    }

    /// Says whether the event is a trade.
    private static func isTrade(_ eventType: String, isin: String, title: String) -> Bool {
        if isDerivative(title) { return false }
        guard !isin.isEmpty else { return false }
        let folded = eventType.uppercased().replacingOccurrences(of: "_", with: "")
        if folded.contains("IPOTRADE") || folded.contains("IPOSUBSCRIPTIONALLOCATION") || folded.contains("SAVEBACK") || folded.contains("SPARECHANGE") {
            return true
        }
        if folded.contains("DIVIDEND") || folded.contains("INTEREST") || folded.contains("ZINS") || folded.contains("IPO")
            || folded.contains("CASHBACK")
            || folded.contains("GIFT") || folded.contains("GESCHENK") || folded.contains("PERK") {
            return false
        }
        return folded.contains("TRADINGTRADE") || folded.contains("TRADINGSAVING") || folded.contains("ORDEREXECUTED")
    }

    /// Factor warrants and knock-outs reuse the underlying's ISIN. They move cash, not the stock lots.
    ///
    /// Knock-outs carry only direction and strike as their title, such as "Long 126,3992 $" or
    /// "Short 27.342,4319 Pt."; without this check they were booked as shares of the underlying.
    static func isDerivative(_ title: String) -> Bool {
        let upper = title
            .uppercased()
            .folding(options: .diacriticInsensitive, locale: Locale(identifier: "de_DE"))
        let compact = upper
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "-", with: "")
        if compact.contains("OPTIONSSCHEIN")
            || compact.contains("KNOCKOUT")
            || compact.contains("HEBELPRODUKT")
            || compact.contains("WARRANT")
            || compact.contains("TURBO")
            || compact.contains("MINIFUTURE") {
            return true
        }
        return upper.range(of: #"^(LONG|SHORT)\s+[0-9][0-9.,]*\s*(\$|€|£|PT\.?|PKT\.?|PUNKTE|USD|EUR|CHF|GBP|JPY)?\s*$"#, options: .regularExpression) != nil
    }

    /// Reads the ISIN from an icon path.
    private static func isin(from icon: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: #"logos/([A-Z]{2}[A-Z0-9]{9}[0-9])"#),
              let match = regex.firstMatch(in: icon, range: NSRange(icon.startIndex..., in: icon)),
              let range = Range(match.range(at: 1), in: icon)
        else { return "" }
        return String(icon[range])
    }

    /// Reads an amount in cents.
    private static func cents(_ amount: [String: Any]?) -> Int? {
        guard let amount, let number = doubleValue(amount["value"]) else { return nil }
        let digits = intValue(amount["fractionDigits"]) ?? 2
        return Int((number * pow(10, Double(digits))).rounded())
    }

    /// Parses a timeline date.
    private static func date(from text: String) -> Date? {
        let normalized = text.replacingOccurrences(of: "+0000", with: "Z")
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: normalized) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: normalized)
    }

    /// Reads a number.
    private static func doubleValue(_ value: Any?) -> Double? {
        switch value {
        case let number as Double: return number
        case let number as Int: return Double(number)
        case let number as NSNumber: return number.doubleValue
        case let text as String: return Double(text.replacingOccurrences(of: ",", with: "."))
        default: return nil
        }
    }

    /// Reads an integer.
    private static func intValue(_ value: Any?) -> Int? {
        switch value {
        case let number as Int: return number
        case let number as NSNumber: return number.intValue
        default: return nil
        }
    }

    /// Reads a share count from a row or its detail texts.
    private static func shareCount(_ row: [String: Any]) -> Double? {
        if let number = doubleValue(row["shares"] ?? row["quantity"] ?? row["netSize"] ?? row["size"]), number > 0 {
            return number
        }
        let subtitle = (row["subtitle"] as? String) ?? ""
        return number(in: subtitle, unit: true)
    }

    /// "0,025303 × 197,60 €" and the Aktien row. Aktienkurs is the price, not the share count.
    private static func transactionShares(in object: Any) -> Double? {
        if let row = object as? [String: Any] {
            let title = ((row["title"] as? String) ?? "")
                .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if title == "transaktion" || title == "transaction", let detail = row["detail"] as? [String: Any] {
                if let display = detail["displayValue"] as? [String: Any],
                   let prefix = display["prefix"] as? String,
                   let shares = number(in: prefix, unit: false) {
                    return shares
                }
                if let text = detail["text"] as? String, text.contains("×") || text.contains(" x "),
                   let shares = number(in: text, unit: false) {
                    return shares
                }
            }
            if ["aktien", "shares", "anteile", "stuck", "stueck"].contains(title),
               !title.contains("kurs"),
               let detail = row["detail"] as? [String: Any],
               let text = detail["text"] as? String,
               let shares = number(in: text, unit: false) {
                return shares
            }
            for value in row.values {
                if let found = transactionShares(in: value) { return found }
            }
        } else if let list = object as? [Any] {
            for value in list {
                if let found = transactionShares(in: value) { return found }
            }
        }
        return nil
    }

    /// Finds a value by a label containing the title.
    private static func labeledText(in object: Any, titles: [String]) -> String? {
        if let row = object as? [String: Any] {
            let title = ((row["title"] as? String) ?? "").folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
            if titles.contains(where: { title.contains($0) }) {
                if let text = row["detail"] as? [String: Any], let value = text["text"] as? String, !value.isEmpty {
                    return value
                }
                if let value = row["detail"] as? String, !value.isEmpty { return value }
            }
            for value in row.values {
                if let found = labeledText(in: value, titles: titles) { return found }
            }
        } else if let list = object as? [Any] {
            for value in list {
                if let found = labeledText(in: value, titles: titles) { return found }
            }
        }
        return nil
    }

    /// Only the order-type row decides. A section that merely links a savings plan does not.
    private static func orderTypeIsSavings(in object: Any) -> Bool? {
        guard let text = exactLabeledText(in: object, titles: ["orderart", "ordertype", "order type", "art"]) else { return nil }
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
        return folded == "sparplan" || folded == "savings plan" || folded == "savingsplan"
    }

    /// Finds a value by an exact label.
    private static func exactLabeledText(in object: Any, titles: [String]) -> String? {
        if let row = object as? [String: Any] {
            let title = ((row["title"] as? String) ?? "")
                .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if titles.contains(title) {
                if let text = row["detail"] as? [String: Any], let value = text["text"] as? String, !value.isEmpty {
                    return value
                }
                if let value = row["detail"] as? String, !value.isEmpty { return value }
            }
            for value in row.values {
                if let found = exactLabeledText(in: value, titles: titles) { return found }
            }
        } else if let list = object as? [Any] {
            for value in list {
                if let found = exactLabeledText(in: value, titles: titles) { return found }
            }
        }
        return nil
    }

    /// Reads a number from a text.
    private static func number(in text: String, unit: Bool) -> Double? {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
        if unit && !folded.contains("stk") && !folded.contains("stuck") && !folded.contains("share") && !folded.contains("anteil") {
            return nil
        }
        guard let expression = try? NSRegularExpression(pattern: #"([0-9]+(?:[.,][0-9]+)?)"#),
              let match = expression.firstMatch(in: folded, range: NSRange(folded.startIndex..., in: folded)),
              let range = Range(match.range(at: 1), in: folded)
        else { return nil }
        return Double(folded[range].replacingOccurrences(of: ",", with: "."))
    }
}

/// Compares live positions with the stored depot.
public enum TradeRepublicSync {
    /// A buy whose price is a few cents per share is a dividend, not a purchase.
    public static func purchase(_ item: TradeRepublicActivity, averageCents: Int) -> Bool {
        guard item.trade, item.amountCents < 0 else { return false }
        let quantity: Double
        if let shares = item.quantity, shares > 0.0000005 {
            quantity = shares
        } else if averageCents > 0 {
            quantity = Double(abs(item.amountCents)) / Double(averageCents)
        } else {
            return true
        }
        guard quantity > 0.0000005 else { return false }
        guard averageCents > 0 else { return true }
        let unit = Int((Double(abs(item.amountCents)) / quantity).rounded())
        return unit >= max(averageCents / 8, 1) && unit <= averageCents * 8
    }

    /// Calculates the depot changes.
    ///
    /// - Parameters:
    ///   - positions: The live positions.
    ///   - holdings: The stored positions.
    ///   - activities: The whole timeline.
    ///   - known: The fingerprints already booked.
    ///   - now: The current time.
    /// - Returns: The changes in the order they must be applied.
    public static func changes(
        positions: [TradeRepublicPosition],
        holdings: [HeldPosition],
        activities: [TradeRepublicActivity],
        known: Set<String>,
        now: Date = FinanceClock.now
    ) -> [TradeRepublicMove] {
        let fresh = activities.filter { !known.contains(TradeRepublicTimeline.fingerprint($0.id)) }
        let live = Dictionary(grouping: positions.filter { $0.quantity > 0.0000005 }, by: { $0.isin.uppercased() })
            .compactMapValues(\.first)
        let leaving = holdings.filter { holding in
            let symbol = normalizedSymbol(holding.symbol)
            return !symbol.isEmpty && live[symbol] == nil && holding.quantity > 0.0000005
        }
        var moves = cashMoves(fresh, leaving: leaving)
        let inputs = ChangeInputs(
            fresh: fresh,
            history: activities,
            known: known,
            giftDates: giftDates(positions: Array(live.values), activities: activities),
            now: now
        )
        var seen = Set<String>()
        for holding in holdings {
            let symbol = normalizedSymbol(holding.symbol)
            guard !symbol.isEmpty else { continue }
            seen.insert(symbol)
            appendStoredHolding(holding, symbol: symbol, position: live[symbol], inputs: inputs, into: &moves)
        }
        for (symbol, position) in live where !seen.contains(symbol) {
            seen.insert(symbol)
            appendNewPosition(position, symbol: symbol, inputs: inputs, into: &moves)
        }
        let extra = Set(fresh.compactMap { item -> String? in
            let symbol = normalizedSymbol(item.isin)
            return item.trade && !symbol.isEmpty && !seen.contains(symbol) ? symbol : nil
        })
        for symbol in extra.sorted() {
            appendClosedInstrument(symbol, inputs: inputs, into: &moves)
        }
        return moves
    }

    /// The timeline values every position's comparison needs.
    private struct ChangeInputs {
        let fresh: [TradeRepublicActivity]
        let history: [TradeRepublicActivity]
        let known: Set<String>
        let giftDates: [String: Date]
        let now: Date
    }

    /// Trims and uppercases an ISIN.
    private static func normalizedSymbol(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    /// Lists the cash movements. Money from a sale that closes a position is booked with that sale.
    private static func cashMoves(_ fresh: [TradeRepublicActivity], leaving: [HeldPosition]) -> [TradeRepublicMove] {
        var moves: [TradeRepublicMove] = []
        for item in fresh where !item.trade {
            let title = item.title.isEmpty ? "Trade Republic" : item.title
            if item.isGrant {
                if (item.quantity ?? 0) > 0.0000005 { continue }
                if item.statementType == "Depotgeschenk" { continue }
                let value = abs(item.amountCents)
                guard value > 0 else { continue }
                moves.append(.grant(id: item.id, date: item.date, title: title, isin: item.isin, name: item.title, quantity: 0, amountCents: value, statementType: item.statementType))
                continue
            }
            if item.amountCents == 0 { continue }
            if item.amountCents > 0 && leaving.contains(where: { claimsSale($0, item: item) }) { continue }
            moves.append(.cash(id: item.id, date: item.date, title: title, amountCents: item.amountCents, statementType: item.statementType))
        }
        return moves
    }

    /// Adds the buys of a position from the fresh timeline and returns the added shares.
    private static func appendBuys(_ position: TradeRepublicPosition, holding: HeldPosition?, inputs: ChangeInputs, into moves: inout [TradeRepublicMove]) -> Double {
        appendBuys(
            position: position,
            holding: holding,
            activities: inputs.fresh,
            history: inputs.history,
            giftDates: inputs.giftDates,
            now: inputs.now,
            into: &moves
        )
    }

    /// Compares one stored holding with its live position.
    private static func appendStoredHolding(
        _ holding: HeldPosition,
        symbol: String,
        position: TradeRepublicPosition?,
        inputs: ChangeInputs,
        into moves: inout [TradeRepublicMove]
    ) {
        guard let position else {
            appendExit(holding, symbol: symbol, activities: inputs.history, known: inputs.known, now: inputs.now, into: &moves)
            return
        }
        let have = holding.quantity + appendBuys(position, holding: holding, inputs: inputs, into: &moves)
        if have - position.quantity > 0.001 {
            appendSales(quantity: have - position.quantity, position: position, holding: holding, activities: inputs.fresh, now: inputs.now, into: &moves)
        }
    }

    /// Adds a live position that has no stored holding yet.
    private static func appendNewPosition(
        _ position: TradeRepublicPosition,
        symbol: String,
        inputs: ChangeInputs,
        into moves: inout [TradeRepublicMove]
    ) {
        let added = appendBuys(position, holding: nil, inputs: inputs, into: &moves)
        guard added - position.quantity > 0.001 else { return }
        let held = HeldPosition(symbol: symbol, name: position.name, quantity: added, purchasePriceCents: position.averageBuyInCents ?? 0, latestLotDate: nil)
        appendSales(quantity: added - position.quantity, position: position, holding: held, activities: inputs.fresh, now: inputs.now, into: &moves)
    }

    /// Books an instrument that was bought and sold entirely between two sessions.
    private static func appendClosedInstrument(_ symbol: String, inputs: ChangeInputs, into moves: inout [TradeRepublicMove]) {
        let name = inputs.fresh.first { $0.isin.caseInsensitiveCompare(symbol) == .orderedSame }?.title ?? symbol
        let phantom = TradeRepublicPosition(isin: symbol, name: name, quantity: 0, averageBuyInCents: nil)
        let added = appendBuys(phantom, holding: nil, inputs: inputs, into: &moves)
        let sales = trades(isin: symbol, activities: inputs.fresh, buying: false, after: nil)
        guard !sales.isEmpty else { return }
        if added > 0.001 {
            let held = HeldPosition(symbol: symbol, name: name, quantity: added, purchasePriceCents: 0, latestLotDate: nil)
            appendSales(quantity: added, position: phantom, holding: held, activities: inputs.fresh, now: inputs.now, into: &moves)
        } else {
            appendLots(
                delta: sales.reduce(0) { $0 + ($1.quantity ?? 0) },
                events: sales,
                buying: false,
                isin: symbol,
                name: name,
                cost: 0,
                now: inputs.now,
                into: &moves
            )
        }
        moves.append(.drop(isin: symbol))
    }

    /// A position the session no longer returns is dropped only when the history has a matching sale.
    /// Without a sale event the holding stays. A leftover quantity is not booked as a sale dated today.
    private static func appendExit(
        _ holding: HeldPosition,
        symbol: String,
        activities: [TradeRepublicActivity],
        known: Set<String>,
        now: Date,
        into moves: inout [TradeRepublicMove]
    ) {
        guard holding.quantity > 0.0000005 else {
            moves.append(.drop(isin: symbol))
            return
        }
        let sales = exitSales(symbol: symbol, name: holding.name, activities: activities)
        let unseen = sales.filter { !known.contains(TradeRepublicTimeline.fingerprint($0.id)) }
        if !unseen.isEmpty {
            appendLots(
                delta: holding.quantity,
                events: unseen,
                buying: false,
                isin: symbol,
                name: holding.name,
                cost: holding.purchasePriceCents,
                now: now,
                into: &moves
            )
        } else if !sales.isEmpty {
            moves.append(.drop(isin: symbol))
        }
    }

    /// Lists the sales that closed a position.
    private static func exitSales(symbol: String, name: String, activities: [TradeRepublicActivity]) -> [TradeRepublicActivity] {
        activities.filter { claimsSale(symbol: symbol, name: name, item: $0) }.sorted { $0.date < $1.date }
    }

    /// Says whether the sale belongs to the held position.
    private static func claimsSale(_ holding: HeldPosition, item: TradeRepublicActivity) -> Bool {
        let symbol = holding.symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return claimsSale(symbol: symbol, name: holding.name, item: item)
    }

    /// Says whether the sale belongs to the instrument.
    private static func claimsSale(symbol: String, name: String, item: TradeRepublicActivity) -> Bool {
        guard item.trade, item.amountCents > 0 else { return false }
        if !item.isin.isEmpty && item.isin.caseInsensitiveCompare(symbol) == .orderedSame { return true }
        let named = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return !named.isEmpty && item.title.localizedCaseInsensitiveContains(named)
    }

    /// Adds the purchases of a position.
    @discardableResult
    private static func appendBuys(
        position: TradeRepublicPosition,
        holding: HeldPosition?,
        activities: [TradeRepublicActivity],
        history: [TradeRepublicActivity],
        giftDates: [String: Date],
        now: Date,
        into moves: inout [TradeRepublicMove]
    ) -> Double {
        let symbol = position.isin.uppercased()
        let name = position.name.isEmpty ? (holding?.name ?? symbol) : position.name
        let giftEvents = history.filter {
            $0.isGrant && matchesInstrument($0, isin: symbol, name: name)
        }.sorted { $0.date < $1.date }
        let chosen = trades(isin: symbol, activities: activities, buying: true, after: nil)
        var sized = chosen.compactMap { event -> TradeRepublicActivity? in
            var copy = event
            if (copy.quantity ?? 0) <= 0.0000005, let average = position.averageBuyInCents, average > 0, copy.amountCents != 0 {
                copy.quantity = Double(abs(copy.amountCents)) / Double(average)
            }
            return purchase(copy, averageCents: position.averageBuyInCents ?? 0) ? copy : nil
        }
        let saleEvents = trades(isin: symbol, activities: history, buying: false, after: nil)
        var covered = sized.reduce(0.0) { $0 + ($1.quantity ?? 0) }
        if holding == nil, saleEvents.isEmpty, position.quantity > 0.0000005, covered > position.quantity + 0.001 {
            let factor = position.quantity / covered
            sized = sized.map { event in
                var copy = event
                copy.quantity = (event.quantity ?? 0) * factor
                return copy
            }
            covered = position.quantity
        }
        for event in sized {
            moves.append(.buy(
                id: event.id,
                date: event.date,
                title: event.title.isEmpty ? name : event.title,
                isin: symbol,
                name: name,
                quantity: event.quantity ?? 0,
                amountCents: event.amountCents,
                savingsPlan: event.savingsPlan
            ))
        }
        let rest = position.quantity - (holding?.quantity ?? 0) - covered
        guard rest > 0.001 else { return covered }
        if TradeRepublicTimeline.isDerivative(name) {
            appendDerivativeBuy(position: position, name: name, rest: rest, history: history, now: now, into: &moves)
            return covered + rest
        }
        let oldest = sized.map(\.date).min() ?? history.map(\.date).min() ?? now
        let date = Calendar.current.date(byAdding: .day, value: -1, to: oldest) ?? oldest
        let cost = position.averageBuyInCents ?? 0
        let bought = history.contains {
            $0.isin.caseInsensitiveCompare(symbol) == .orderedSame && purchase($0, averageCents: cost)
        }
        if !bought {
            let giftDate = giftEvents.map(\.date).min() ?? giftDates[symbol] ?? date
            let eventValue = giftEvents.map { abs($0.amountCents) }.first { $0 > 0 } ?? 0
            moves.append(.grant(
                id: "gift-\(symbol)",
                date: giftDate,
                title: name,
                isin: symbol,
                name: name,
                quantity: rest,
                amountCents: giftValueCents(quantity: rest, averageCents: cost, eventAmount: eventValue),
                statementType: "Depotgeschenk"
            ))
            return covered + rest
        }
        guard cost > 0 else { return covered }
        moves.append(.shares(
            id: "open-\(symbol)",
            date: date,
            isin: symbol,
            name: name,
            quantity: rest,
            unitCents: cost
        ))
        return covered + rest
    }

    /// Adds the lot of a derivative position at its real price and purchase date.
    ///
    /// Derivative trades carry the underlying's ISIN in the timeline, so they never match the product's own
    /// ISIN; they are matched by the product title instead. Without a matching trade the average buy-in is
    /// still shown as a plain opening lot, never as a gift.
    ///
    /// - Parameters:
    ///   - position: The live derivative position.
    ///   - name: The product title.
    ///   - rest: The shares not yet in the depot.
    ///   - history: The whole timeline.
    ///   - now: The current time, used when nothing else dates the lot.
    ///   - moves: The list the lot is appended to.
    private static func appendDerivativeBuy(
        position: TradeRepublicPosition,
        name: String,
        rest: Double,
        history: [TradeRepublicActivity],
        now: Date,
        into moves: inout [TradeRepublicMove]
    ) {
        let symbol = position.isin.uppercased()
        let unit = position.averageBuyInCents ?? 0
        let buys = history.filter { derivativeBuy($0, name: name) }.sorted { $0.date < $1.date }
        guard unit > 0 else { return }
        if let first = buys.first {
            moves.append(.derivativeBuy(id: "derivative-\(symbol)", date: first.date, isin: symbol, name: name, quantity: rest, unitCents: unit))
        } else {
            moves.append(.shares(id: "open-\(symbol)", date: now, isin: symbol, name: name, quantity: rest, unitCents: unit))
        }
    }

    /// Says whether the activity is a cash-out purchase of the derivative with this product title.
    static func derivativeBuy(_ item: TradeRepublicActivity, name: String) -> Bool {
        guard item.amountCents < 0, !item.isGrant, isDerivativeTitle(item.title, matches: name) else { return false }
        return item.eventType.uppercased().contains("TRADE") || item.statementType.isEmpty
    }

    /// Compares two product titles without case or spacing differences.
    private static func isDerivativeTitle(_ title: String, matches name: String) -> Bool {
        let lhs = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let rhs = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return !lhs.isEmpty && lhs.caseInsensitiveCompare(rhs) == .orderedSame
    }

    /// Returns a gift's value.
    private static func giftValueCents(quantity: Double, averageCents: Int, eventAmount: Int) -> Int {
        if eventAmount > 0 { return eventAmount }
        guard quantity > 0.0000005, averageCents > 0 else { return 0 }
        return Int((quantity * Double(averageCents)).rounded())
    }

    /// Finds the dates of gifted shares.
    public static func giftDates(
        positions: [TradeRepublicPosition],
        activities: [TradeRepublicActivity]
    ) -> [String: Date] {
        var unused = activities.filter(\.isGrant).sorted { $0.date < $1.date }
        let gifts = positions.filter { position in
            !TradeRepublicTimeline.isDerivative(position.name) && !activities.contains {
                $0.isin.caseInsensitiveCompare(position.isin) == .orderedSame
                    && purchase($0, averageCents: position.averageBuyInCents ?? 0)
            }
        }
        var dates: [String: Date] = [:]
        for position in gifts {
            let symbol = position.isin.uppercased()
            if let event = unused.first(where: { matchesInstrument($0, isin: position.isin, name: position.name) }) {
                dates[symbol] = event.date
                unused.removeAll { $0.id == event.id }
            }
        }
        let remaining = gifts.filter { dates[$0.isin.uppercased()] == nil }.sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
        let unnamed = unused.filter(\.isin.isEmpty)
        for (position, event) in zip(remaining, unnamed) {
            dates[position.isin.uppercased()] = event.date
        }
        return dates
    }

    /// Says whether the activity belongs to an instrument.
    public static func matchesInstrument(_ item: TradeRepublicActivity, isin: String, name: String) -> Bool {
        let symbol = isin.trimmingCharacters(in: .whitespacesAndNewlines)
        if !item.isin.isEmpty, !symbol.isEmpty, item.isin.caseInsensitiveCompare(symbol) == .orderedSame {
            return true
        }
        let named = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let titled = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard named.count >= 4, titled.count >= 4 else { return false }
        return titled.localizedStandardContains(named) || named.localizedStandardContains(titled)
    }

    /// Adds sales for a reduced quantity.
    private static func appendSales(
        quantity: Double,
        position: TradeRepublicPosition,
        holding: HeldPosition,
        activities: [TradeRepublicActivity],
        now: Date,
        into moves: inout [TradeRepublicMove]
    ) {
        let symbol = position.isin.uppercased()
        let name = position.name.isEmpty ? holding.name : position.name
        let chosen = trades(isin: symbol, activities: activities, buying: false, after: nil)
        if chosen.isEmpty { return }
        appendLots(delta: quantity, events: chosen, buying: false, isin: symbol, name: name, cost: holding.purchasePriceCents, now: now, into: &moves)
    }

    /// Distributes a change across lots.
    private static func appendLots(
        delta: Double,
        events: [TradeRepublicActivity],
        buying: Bool,
        isin: String,
        name: String,
        cost: Int,
        now: Date,
        into moves: inout [TradeRepublicMove]
    ) {
        let chosen = events.isEmpty ? [] : events
        if !chosen.isEmpty, chosen.allSatisfy({ ($0.quantity ?? 0) > 0.0000005 }) {
            for event in chosen {
                moves.append(lot(
                    id: event.id,
                    date: event.date,
                    title: event.title.isEmpty ? name : event.title,
                    isin: isin,
                    name: name,
                    quantity: event.quantity ?? 0,
                    amountCents: event.amountCents,
                    buying: buying
                ))
            }
            return
        }
        if chosen.isEmpty {
            guard buying, delta > 0.0000005 else { return }
            let amount = Int((delta * Double(cost)).rounded())
            moves.append(lot(id: "delta-\(isin)-buy", date: now, title: name, isin: isin, name: name, quantity: delta, amountCents: -amount, buying: true))
            return
        }
        let weights = chosen.map { max(Double(abs($0.amountCents)), 1) }
        let sum = weights.reduce(0, +)
        var used = 0.0
        for (index, event) in chosen.enumerated() {
            let quantity = index == chosen.count - 1 ? delta - used : (delta * weights[index] / sum)
            used += quantity
            guard quantity > 0.0000005 else { continue }
            moves.append(lot(
                id: event.id,
                date: event.date,
                title: event.title.isEmpty ? name : event.title,
                isin: isin,
                name: name,
                quantity: quantity,
                amountCents: event.amountCents,
                buying: buying
            ))
        }
    }

    /// Builds one lot.
    private static func lot(
        id: String,
        date: Date,
        title: String,
        isin: String,
        name: String,
        quantity: Double,
        amountCents: Int,
        buying: Bool
    ) -> TradeRepublicMove {
        if buying {
            return .buy(id: id, date: date, title: title, isin: isin, name: name, quantity: quantity, amountCents: amountCents, savingsPlan: false)
        }
        return .sale(id: id, date: date, title: title, isin: isin, name: name, quantity: quantity, amountCents: amountCents)
    }

    /// Buys or sales for one ISIN, oldest first. With a latest lot date, only later events count.
    /// Without one, every event counts. A buy keeps its own share count instead of the position delta.
    private static func trades(
        isin: String,
        activities: [TradeRepublicActivity],
        buying: Bool,
        after latest: Date?
    ) -> [TradeRepublicActivity] {
        let rows = activities.filter { item in
            item.trade && item.isin.caseInsensitiveCompare(isin) == .orderedSame && (buying ? item.amountCents < 0 : item.amountCents > 0)
        }.sorted { $0.date < $1.date }
        if let latest {
            return rows.filter { $0.date > latest }
        }
        return rows
    }
}

/// Reads the live savings plans.
public enum TradeRepublicPlans {
    /// Reads plans from a response.
    public static func read(text: String) -> [TradeRepublicPlan] {
        guard let start = text.firstIndex(where: { $0 == "{" || $0 == "[" }),
              let object = try? JSONSerialization.jsonObject(with: Data(text[start...].utf8))
        else { return [] }
        var found: [TradeRepublicPlan] = []
        collect(object, into: &found)
        var byISIN: [String: TradeRepublicPlan] = [:]
        for plan in found {
            let key = plan.isin.uppercased()
            if let existing = byISIN[key], existing.active, !plan.active { continue }
            byISIN[key] = plan
        }
        return byISIN.values.sorted { $0.isin < $1.isin }
    }

    /// Maps an interval to a cadence.
    public static func cadence(for interval: String) -> Cadence {
        let folded = interval.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
        if folded.contains("second") || folded.contains("two") || folded.contains("bi") { return .biweekly }
        if folded.contains("week") { return .weekly }
        if folded.contains("year") { return .yearly }
        return .monthly
    }

    /// Collects plans from nested JSON.
    private static func collect(_ object: Any, into found: inout [TradeRepublicPlan]) {
        if let row = object as? [String: Any] {
            if let plan = plan(from: row) { found.append(plan) }
            for value in row.values { collect(value, into: &found) }
        } else if let list = object as? [Any] {
            for value in list { collect(value, into: &found) }
        }
    }

    /// Reads one plan.
    private static func plan(from row: [String: Any]) -> TradeRepublicPlan? {
        let isin = ((row["instrumentId"] as? String) ?? (row["isin"] as? String) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
        guard isin.count == 12 else { return nil }
        let interval = (row["interval"] as? String) ?? ""
        guard !interval.isEmpty else { return nil }
        guard let amount = cents(row["amount"]), amount > 0 else { return nil }
        let status = ((row["status"] as? String) ?? "ACTIVE").uppercased()
        let inactive = status.contains("CANCEL") || status.contains("DELETE") || status.contains("PAUSE") || status.contains("INACTIVE")
        let name = ((row["name"] as? String) ?? (row["instrumentName"] as? String) ?? (row["title"] as? String) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return TradeRepublicPlan(isin: isin, name: name, amountCents: amount, interval: interval, active: !inactive)
    }

    /// Reads an amount in cents.
    private static func cents(_ value: Any?) -> Int? {
        if let row = value as? [String: Any] {
            let number: Double?
            switch row["value"] {
            case let amount as Double: number = amount
            case let amount as Int: number = Double(amount)
            case let amount as NSNumber: number = amount.doubleValue
            case let text as String: number = Double(text.replacingOccurrences(of: ",", with: "."))
            default: number = nil
            }
            guard let number else { return nil }
            let digits = (row["fractionDigits"] as? Int) ?? (row["fractionDigits"] as? NSNumber)?.intValue ?? 2
            return Int((number * pow(10, Double(digits))).rounded())
        }
        if let number = value as? Double { return Int((number * 100).rounded()) }
        if let number = value as? Int { return number * 100 }
        if let number = value as? NSNumber { return Int((number.doubleValue * 100).rounded()) }
        return nil
    }
}
