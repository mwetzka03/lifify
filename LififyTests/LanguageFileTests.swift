import Foundation
import LififyChallenges
import LififyCore
import Testing

extension LififyRuleTests {
    /// The language files behind `Strings`.
    @Suite("Language files")
    struct LanguageFileTests {
        @Test func bothLanguagesHoldTheSameKeysAndPlaceholders() {
            for table in Localizer.tables {
                let german = Localizer.entries(table, language: "de")
                let english = Localizer.entries(table, language: "en")
                #expect(!german.isEmpty, "\(table) is empty")
                #expect(Set(german.keys) == Set(english.keys), "\(table) keys differ")
                for (key, text) in german {
                    #expect(placeholders(text) == placeholders(english[key] ?? ""), "\(table).\(key)")
                }
            }
        }

        @Test func dataKeysFindTheirTexts() {
            #expect(Localizer.text("Challenges", "badge.depot-10000000.name", language: "de") == "Porsche 911")
            #expect(Localizer.text("General", "weekday.short.2", language: "en") == "Mon")
            #expect(Localizer.text("Health", "muscle.unknown", fallback: "Unknown") == "Unknown")
        }

        @Test func valuesFillTheirPlaceholdersInOrder() {
            #expect(Localizer.format("Finance", "edit", "Miete") == L("Miete bearbeiten", "Edit Miete"))
            #expect(Strings.Finance.edit(12) == L("12 bearbeiten", "Edit 12"))
        }

        /// The placeholders of a text, such as ["%1$@", "%2$@"], sorted.
        private func placeholders(_ text: String) -> [String] {
            let regex = try! NSRegularExpression(pattern: "%\\d+\\$@")
            return regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
                .map { String(text[Range($0.range, in: text)!]) }.sorted()
        }
    }
}
