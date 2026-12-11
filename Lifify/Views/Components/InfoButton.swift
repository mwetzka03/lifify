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
        .accessibilityLabel(L("Info", "Info"))
        .accessibilityHint(text)
        .popover(isPresented: $isShown, arrowEdge: .top) {
            // Explicit colors: a section header would otherwise pass its gray into the bubble.
            Text(text)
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

/// An explanation inside a list or card where no title is near: only the "i" at the right edge,
/// so the screen carries no small print.
struct InfoNote: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        HStack {
            Spacer(minLength: 0)
            InfoButton(text: text)
        }
        .frame(minHeight: 28)
    }
}
