import Foundation
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The text of an info bubble: line breaks and bold marks from the language files.
    @Suite("Info text")
    struct InfoTextTests {
        @Test func boldMarksBecomeBoldAndDisappear() {
            let text = InfoText.attributed("Price **per hour** in coins.")
            #expect(String(text.characters) == "Price per hour in coins.")
            let bold = text.runs.filter { $0.inlinePresentationIntent?.contains(.stronglyEmphasized) == true }
            #expect(bold.map { String(text[$0.range].characters) } == ["per hour"])
        }

        @Test func lineBreaksStayAsWritten() {
            let text = InfoText.attributed("What it does.\nThe rule.\n\n**Example:** 10 coins.")
            #expect(String(text.characters) == "What it does.\nThe rule.\n\nExample: 10 coins.")
        }

        @Test func escapedStarStaysLiteral() {
            #expect(InfoText.plain("2 \\* 3 = 6") == "2 * 3 = 6")
        }

        @Test func plainTextIsUnchanged() {
            let text = "Ordnet die Challenge ein: Hoch steht oben (Beispiel: „Steuer“)."
            #expect(InfoText.plain(text) == text)
        }
    }
}
