import Foundation
import LififyCore

/// Keeps names and IBANs out of what leaves the iPhone.
///
/// A person gets a number the first time Lifify meets the name ("Person 1", "Person 2"). The number stays
/// the same afterwards, so Ultron can talk about the same person over time. The map lives on this device only
/// and is not part of a backup.
@MainActor
enum UltronPeople {
    static let storageKey = "lifify.ultron.people"

    /// The stored map from a lower-case name to its number.
    private static func map(_ defaults: UserDefaults) -> [String: Int] {
        (defaults.dictionary(forKey: storageKey) as? [String: Int]) ?? [:]
    }

    /// The placeholder of a name, such as "Person 2". A new name takes the next number.
    static func label(for name: String, defaults: UserDefaults = AppDefaults.store) -> String {
        let key = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var known = map(defaults)
        if let number = known[key] { return "Person \(number)" }
        let number = (known.values.max() ?? 0) + 1
        known[key] = number
        defaults.set(known, forKey: storageKey)
        return "Person \(number)"
    }

    /// The real name behind "Person 2", or the text itself when it is no placeholder, so a new name passes through.
    static func realName(for text: String, names: [String], defaults: UserDefaults = AppDefaults.store) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let known = map(defaults)
        for name in names where known[name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()].map({ "person \($0)" }) == trimmed.lowercased() {
            return name
        }
        return trimmed
    }
}

/// Removes IBANs and known names from free text.
enum UltronRedaction {
    /// An IBAN with or without blanks: two letters, two digits, then groups of four and a short rest.
    private static let ibanPattern = #"\b[A-Z]{2}\d{2}(?: ?[A-Z0-9]{4}){2,7}(?: ?[A-Z0-9]{1,3})?\b"#

    /// Replaces every IBAN by `[IBAN]`.
    static func withoutIBAN(_ text: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: ibanPattern, options: [.caseInsensitive]) else { return text }
        let range = NSRange(text.startIndex..., in: text)
        return regex.stringByReplacingMatches(in: text, range: range, withTemplate: "[IBAN]")
    }

    /// Replaces every whole word equal to a known name by its placeholder, ignoring case. Longer names go first.
    @MainActor
    static func withoutNames(_ text: String, names: [String], defaults: UserDefaults = AppDefaults.store) -> String {
        var result = text
        for name in names.sorted(by: { $0.count > $1.count }) where !name.trimmingCharacters(in: .whitespaces).isEmpty {
            let escaped = NSRegularExpression.escapedPattern(for: name.trimmingCharacters(in: .whitespacesAndNewlines))
            guard let regex = try? NSRegularExpression(pattern: "(?<![\\p{L}\\p{N}])\(escaped)(?![\\p{L}\\p{N}])", options: [.caseInsensitive]) else { continue }
            let label = UltronPeople.label(for: name, defaults: defaults)
            let range = NSRange(result.startIndex..., in: result)
            result = regex.stringByReplacingMatches(in: result, range: range, withTemplate: NSRegularExpression.escapedTemplate(for: label))
        }
        return result
    }

    /// A text for the file: no IBAN and no known name.
    @MainActor
    static func clean(_ text: String, names: [String], defaults: UserDefaults = AppDefaults.store) -> String {
        withoutNames(withoutIBAN(text), names: names, defaults: defaults)
    }
}
