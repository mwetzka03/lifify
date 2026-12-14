import Foundation

/// The texts the app shows. Each area has a nested enum (`Strings.General`, `Strings.Finance`,
/// `Strings.Challenges`, `Strings.Health`) whose constants and functions read one language file
/// per language: `Resources/de.lproj/<Area>.strings` and `Resources/en.lproj/<Area>.strings`.
/// A text with values is a function whose arguments fill its placeholders in order.
public enum Strings {}

/// Reads texts from the language files of the language chosen in the app.
public enum Localizer {
    /// The languages the app has files for; another language is a new `.lproj` folder and a case here.
    public static let languages = ["de", "en"]

    /// The language chosen in the app: "en" or the default "de".
    public static var language: String {
        AppDefaults.store.string(forKey: "appLanguage") == "en" ? "en" : "de"
    }

    /// One bundle per language folder, opened once.
    private static let bundles: [String: Bundle] = Dictionary(uniqueKeysWithValues: languages.compactMap { code in
        Bundle.module.path(forResource: code, ofType: "lproj").flatMap(Bundle.init(path:)).map { (code, $0) }
    })

    /// The text of a key in a table.
    ///
    /// - Parameters:
    ///   - table: The language file's name, such as "Finance".
    ///   - key: The text's key.
    ///   - language: The language; the app's choice by default, the widgets pass their snapshot's.
    ///   - fallback: The text when the file has no such key, for keys built from data such as a
    ///     muscle name; without it a missing key shows marked, so it is noticed.
    /// - Returns: The text.
    public static func text(_ table: String, _ key: String, language: String? = nil, fallback: String? = nil) -> String {
        let bundle = bundles[language ?? self.language] ?? bundles["de"]
        let missing = fallback ?? "⚠︎\(key)"
        return bundle?.localizedString(forKey: key, value: missing, table: table) ?? missing
    }

    /// The language files' names.
    public static let tables = ["General", "Finance", "Challenges", "Health"]

    /// Every entry of one language file, for the check that both languages hold the same keys.
    public static func entries(_ table: String, language: String) -> [String: String] {
        guard let url = bundles[language]?.url(forResource: table, withExtension: "strings"),
              let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String]
        else { return [:] }
        return plist
    }

    /// The text of a key with its placeholders (`%1$@`, `%2$@`, …) filled in order.
    ///
    /// Each value is written as string interpolation would write it, so a text reads exactly as
    /// it did when it was a literal in the code.
    public static func format(_ table: String, _ key: String, _ values: Any...) -> String {
        let template = text(table, key)
        return String(format: template, arguments: values.map { "\($0)" as NSString })
    }
}
