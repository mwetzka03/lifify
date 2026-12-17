import SwiftUI

/// Carries the measured height of a sheet's content.
private struct SheetContentHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// Makes a sheet exactly as tall as its content, so no empty space is left below the buttons.
struct FittingSheet: ViewModifier {
    @State private var height: CGFloat = 320

    func body(content: Content) -> some View {
        content
            .fixedSize(horizontal: false, vertical: true)
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(key: SheetContentHeightKey.self, value: proxy.size.height)
                }
            }
            .onPreferenceChange(SheetContentHeightKey.self) { height = $0 }
            .frame(maxHeight: .infinity, alignment: .top)
            .presentationDetents([.height(height + 8)])
    }
}

extension View {
    /// Sizes the sheet to its content with a detent of the measured height.
    func fittingSheet() -> some View {
        modifier(FittingSheet())
    }
}
