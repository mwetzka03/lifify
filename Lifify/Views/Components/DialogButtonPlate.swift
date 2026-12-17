import SwiftUI

/// The capsule behind the buttons of a confirmation card or sheet: a filled plate for the
/// action and a grey one for cancel, so every question in the app looks the same.
struct DialogButtonPlate: ViewModifier {
    /// The plate's fill; nil draws the grey cancel plate.
    let fill: Color?

    func body(content: Content) -> some View {
        content
            .fontWeight(fill == nil ? .regular : .semibold)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .foregroundStyle(fill == nil ? Color.primary : Color.white)
            .background(fill ?? Color.secondary.opacity(0.16), in: Capsule())
    }
}

extension View {
    /// Draws the filled plate of a dialog's action button.
    func dialogActionPlate(_ fill: Color) -> some View {
        modifier(DialogButtonPlate(fill: fill))
    }

    /// Draws the grey plate of a dialog's cancel button.
    func dialogCancelPlate() -> some View {
        modifier(DialogButtonPlate(fill: nil))
    }
}
