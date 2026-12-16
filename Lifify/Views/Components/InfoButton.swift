import LififyCore
import SwiftUI

/// An "i" at the right edge that shows an explanation in a small bubble, so screens carry no
/// long footers under their sections.
struct InfoButton: View {
    let text: String
    @AppStyle private var style
    @State private var isShown = false

    var body: some View {
        Button {
            isShown = true
        } label: {
            Image(systemName: "info.circle")
                .font(.body.weight(.regular))
                .foregroundStyle(style.accent)
                .frame(minWidth: 28, minHeight: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(Strings.General.info)
        .accessibilityHint(InfoText.plain(text))
        .popover(isPresented: $isShown, arrowEdge: .top) {
            // Explicit colors: a section header would otherwise pass its gray into the bubble.
            Text(InfoText.attributed(text))
                .font(.callout)
                .foregroundStyle(Color.primary)
                .textCase(nil)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(16)
                .frame(width: 300, alignment: .leading)
                .presentationCompactAdaptation(.popover)
        }
    }
}

/// Reads the text of an info bubble. The language files break it into lines with `\n` and mark a
/// few words bold with `**…**`; only that inline Markdown is read, line breaks stay as written.
enum InfoText {
    /// The text with bold marks applied and line breaks kept; an unreadable text stays as written.
    static func attributed(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }

    /// The text without its marks, for VoiceOver.
    static func plain(_ text: String) -> String {
        String(attributed(text).characters)
    }
}

/// A section title with its explanation behind an "i" at the right edge.
struct InfoHeader: View {
    let title: String
    let info: String

    init(_ title: String, info: String) {
        self.title = title
        self.info = info
    }

    var body: some View {
        HStack(alignment: .center) {
            Text(title)
            Spacer(minLength: 8)
            if !info.isEmpty {
                InfoButton(text: info)
                    .textCase(nil)
            }
        }
    }
}

extension View {
    /// Puts an "i" at the right end of this row, for a field or picker whose explanation has no
    /// title of its own to sit next to, so it never takes a row of its own.
    func infoAccessory(_ text: String) -> some View {
        HStack(spacing: 8) {
            self
            InfoButton(text: text)
        }
    }
}
