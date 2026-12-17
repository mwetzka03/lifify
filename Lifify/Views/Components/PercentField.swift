import LififyCore
import SwiftUI

/// When a ``LiveNumberField`` hands its value over.
enum NumberCommitMode {
    /// Every valid keystroke is saved at once. For values that are simply stored.
    case whileTyping
    /// The value is saved on return, on focus loss, or when the field goes away while
    /// it holds typed text. For values whose saving recomputes other values, where an
    /// intermediate "0" or "3" on the way to "35" would already change the rest.
    case whenDone
}

/// A number input that keeps its own text while typing and hands valid values over.
///
/// The text is never rewritten while the field has focus, so "0," stays "0," on the way to
/// "0,22". A field must not lose typed text when the person goes back with the keyboard still
/// open: in ``NumberCommitMode/whileTyping`` every keystroke is already saved, in
/// ``NumberCommitMode/whenDone`` the pending text is saved when the field goes away. Text the
/// person did not type (the formatted stored value) is never written back, so a row that only
/// scrolls out of view changes nothing. Percent and euro fields share it.
struct LiveNumberField<Value: Equatable>: View {
    /// The stored value, or `nil` while none is set.
    let value: Value?
    /// The unit after the field, such as "%" or "€".
    let unit: String
    /// The field's width.
    var width: CGFloat = 64
    /// Turns a value into text; `nil` and zero should give an empty field.
    let format: (Value?) -> String
    /// Reads text: `.some(nil)` for an empty field, `nil` for text that is no number.
    let parse: (String) -> Value??
    /// When typed values are handed over.
    var mode: NumberCommitMode = .whileTyping
    /// Receives the typed value; an empty field gives `nil`.
    let onCommit: (Value?) -> Void

    @State private var text = ""
    /// Whether the text holds typed input that has not been handed over yet.
    @State private var pending = false
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 4) {
            TextField("–", text: $text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: width)
                .focused($focused)
                .onSubmit { focused = false }
            Text(unit).foregroundStyle(.secondary)
        }
        .onAppear { text = format(value) }
        .onChange(of: value) { _, stored in
            if !focused { text = format(stored) }
        }
        .onChange(of: text) { _, typed in
            if focused { typedText(typed) }
        }
        .onChange(of: focused) { _, isFocused in
            if !isFocused { commit() }
        }
        .onDisappear { if pending { handOver(text) } }
        .toolbar {
            if focused {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(Strings.General.done2) { focused = false }
                }
            }
        }
    }

    /// Reacts to a keystroke: saves it at once or keeps it pending, by the commit mode.
    private func typedText(_ typed: String) {
        switch mode {
        case .whileTyping: handOver(typed)
        case .whenDone: pending = true
        }
    }

    /// Hands over typed text that reads as a number and differs from the stored value.
    private func handOver(_ typed: String) {
        pending = false
        guard let parsed = parse(typed), parsed != value else { return }
        onCommit(parsed)
    }

    /// Hands over the typed value when editing ends and tidies the text; text that is no number
    /// keeps the old value.
    private func commit() {
        pending = false
        guard let parsed = parse(text) else {
            text = format(value)
            return
        }
        if parsed != value { onCommit(parsed) }
        // Runs only after focus is gone (return ends editing too), so this rewrite does not
        // count as typing.
        text = format(parsed)
    }
}

/// A percent input built on ``LiveNumberField``.
struct PercentField: View {
    /// The value in percent, or `nil` while none is set.
    let percent: Double?
    /// The most decimals the field shows.
    var digits = 1
    /// When typed values are handed over.
    var mode: NumberCommitMode = .whileTyping
    /// Receives the typed percent; an empty field gives `nil`.
    let onCommit: (Double?) -> Void

    var body: some View {
        LiveNumberField(value: percent, unit: "%", format: { Self.text($0, digits: digits) }, parse: Self.percent(from:),
                        mode: mode, onCommit: onCommit)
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
    ///
    /// - Parameters:
    ///   - basisPoints: The stored value.
    ///   - mode: When typed values are handed over.
    ///   - onCommit: Receives the typed value in basis points; an empty field gives 0.
    init(basisPoints: Int, mode: NumberCommitMode = .whileTyping, onCommit: @escaping (Int) -> Void) {
        self.init(percent: Double(basisPoints) / 100, digits: 2, mode: mode) { value in
            onCommit(Int(((value ?? 0) * 100).rounded()))
        }
    }
}

/// A euro input in whole cents built on ``LiveNumberField``.
struct EuroField: View {
    /// The amount in cents, or `nil` while none is set.
    let cents: Int?
    /// Receives the typed amount; an empty field gives `nil`.
    let onCommit: (Int?) -> Void

    var body: some View {
        LiveNumberField(value: cents, unit: "€", width: 80, format: Self.text, parse: Self.cents(from:), onCommit: onCommit)
    }

    /// An amount as text without the currency sign; zero and `nil` show an empty field.
    static func text(_ cents: Int?) -> String {
        guard let cents, cents != 0 else { return "" }
        let formatter = NumberFormatter()
        formatter.locale = AppDate.locale
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: Double(cents) / 100)) ?? ""
    }

    /// Reads "12,50" as 1,250 cents; an empty field is `.some(nil)`, other text `nil`.
    static func cents(from text: String) -> Int?? {
        let cleaned = text.trimmingCharacters(in: .whitespaces)
        if cleaned.isEmpty { return .some(nil) }
        guard let cents = Money.cents(from: cleaned), cents >= 0 else { return nil }
        return .some(cents)
    }
}
