import LififyCore
import SwiftUI

/// A percent input that keeps its own text while typing and hands the value over only when the
/// field loses focus or the keyboard's done button is tapped.
///
/// A field bound straight to stored data wrote on every keystroke; the screen then rebuilt and
/// the field lost focus, so a value like 12.5 or 0.22 could not be typed at all.
struct PercentField: View {
    /// The value in percent, or `nil` while none is set.
    let percent: Double?
    /// The most decimals the field shows.
    var digits = 1
    /// Receives the typed percent; an empty field gives `nil`.
    let onCommit: (Double?) -> Void

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 4) {
            TextField("–", text: $text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 64)
                .focused($focused)
                .onSubmit(commit)
            Text("%").foregroundStyle(.secondary)
        }
        .onAppear { text = Self.text(percent, digits: digits) }
        .onChange(of: percent) { _, value in
            if !focused { text = Self.text(value, digits: digits) }
        }
        .onChange(of: focused) { _, isFocused in
            if !isFocused { commit() }
        }
        .toolbar {
            if focused {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(L("Fertig", "Done")) { focused = false }
                }
            }
        }
    }

    /// Hands over the typed value; text that is no number keeps the old value.
    private func commit() {
        guard let value = Self.percent(from: text) else {
            text = Self.text(percent, digits: digits)
            return
        }
        if value != percent { onCommit(value) }
        text = Self.text(value, digits: digits)
    }

    /// A percent as text in the app's language; zero and `nil` show an empty field, so typing
    /// needs no deleting first.
    static func text(_ percent: Double?, digits: Int) -> String {
        guard let percent, percent != 0 else { return "" }
        let formatter = NumberFormatter()
        formatter.locale = AppDate.locale
        formatter.maximumFractionDigits = digits
        return formatter.string(from: NSNumber(value: percent)) ?? ""
    }

    /// Reads "12,5" or "12.5" as 12.5, capped at 100; an empty field is `.some(nil)`, other text `nil`.
    static func percent(from text: String) -> Double?? {
        let cleaned = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        if cleaned.isEmpty { return .some(nil) }
        guard let value = Double(cleaned), value >= 0 else { return nil }
        return .some(min(value, 100))
    }
}

extension PercentField {
    /// A field for basis points (10,000 = 100 %), as the rebalancing stores its targets.
    init(basisPoints: Int, onCommit: @escaping (Int) -> Void) {
        self.init(percent: Double(basisPoints) / 100, digits: 1) { value in
            onCommit(Int(((value ?? 0) * 100).rounded()))
        }
    }
}
