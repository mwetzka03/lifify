import Foundation
import LififyCore
import LififyHealth

/// A refused entry, with the sentence Ultron gets back.
struct UltronRejection: Error {
    let message: String
}

/// What an entry did: the sentence for Ultron, a sentence without amounts for a locked finance area,
/// and how to take a new record back.
struct UltronOutcome {
    var message: String
    var lockedMessage: String?
    var undo: UltronUndo?

    init(_ message: String, locked: String? = nil, undo: UltronUndo? = nil) {
        self.message = message
        self.lockedMessage = locked
        self.undo = undo
    }
}

/// Reads the typed fields of an entry. A missing or wrongly typed field refuses the entry.
struct UltronFields {
    let values: [String: JSONValue]

    /// The longest text Lifify takes in a field.
    static let maxText = 200
    /// The largest amount in euros.
    static let maxEuros = 10_000_000.0

    func text(_ key: String) throws -> String? {
        guard let value = values[key], value != .null else { return nil }
        guard case .string(let raw) = value else { throw Self.invalid(key) }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count <= Self.maxText else { throw Self.invalid(key) }
        return trimmed.isEmpty ? nil : trimmed
    }

    func requiredText(_ key: String) throws -> String {
        guard let text = try text(key) else { throw Self.missing(key) }
        return text
    }

    func bool(_ key: String) throws -> Bool {
        guard let value = values[key], value != .null else { throw Self.missing(key) }
        guard case .bool(let flag) = value else { throw Self.invalid(key) }
        return flag
    }

    /// An amount in euros as whole cents, rounded to the cent. Zero is allowed only when `allowZero`.
    func cents(_ key: String, allowZero: Bool = false) throws -> Int? {
        guard let value = values[key], value != .null else { return nil }
        guard case .number(let euros) = value, euros.isFinite, euros >= 0, euros <= Self.maxEuros else { throw Self.invalid(key) }
        let decimal = (Decimal(string: "\(euros)") ?? 0) * 100
        var rounded = Decimal()
        var source = decimal
        NSDecimalRound(&rounded, &source, 0, .plain)
        let cents = NSDecimalNumber(decimal: rounded).intValue
        guard allowZero || cents > 0 else { throw Self.invalid(key) }
        return cents
    }

    func requiredCents(_ key: String) throws -> Int {
        guard let cents = try cents(key) else { throw Self.missing(key) }
        return cents
    }

    /// A day as `yyyy-MM-dd`.
    func day(_ key: String) throws -> Date? {
        guard let text = try text(key) else { return nil }
        guard let date = NutritionPlan.date(from: text), NutritionPlan.dayKey(date) == text else { throw Self.invalid(key) }
        return date
    }

    /// A whole number from 0 to `limit`.
    func count(_ key: String, limit: Int) throws -> Int? {
        guard let value = values[key], value != .null else { return nil }
        guard case .number(let number) = value, number.isFinite, number >= 0, number <= Double(limit), number == number.rounded() else {
            throw Self.invalid(key)
        }
        return Int(number)
    }

    /// An id of an existing record.
    func id(_ key: String = "id") throws -> UUID {
        let text = try requiredText(key)
        guard let id = UUID(uuidString: text) else { throw Self.invalid(key) }
        return id
    }

    private static func missing(_ key: String) -> UltronRejection { UltronRejection(message: Strings.General.ultronRefusedMissing(key)) }
    private static func invalid(_ key: String) -> UltronRejection { UltronRejection(message: Strings.General.ultronRefusedInvalid(key)) }
}
