import LififyCore
import SwiftUI

/// The colors of the chosen style in the current appearance, read in one place instead of
/// repeating the color scheme and the stored palette in every view.
///
/// Use `@AppStyle private var style` and then `style.accent`, `style.cardFill`, and so on. The
/// view updates when the appearance or the style changes.
@propertyWrapper
struct AppStyle: DynamicProperty {
    @Environment(\.colorScheme) private var scheme
    @AppStorage(AppPalette.storageKey) private var paletteRaw = AppPalette.green.rawValue

    /// Creates the reader.
    init() {}

    /// The current colors.
    var wrappedValue: AppStyleColors {
        AppStyleColors(scheme: scheme, palette: AppPalette.resolved(paletteRaw))
    }
}

/// The style colors of one appearance and palette.
struct AppStyleColors {
    /// The system color scheme, for the few places that branch on it.
    let scheme: ColorScheme
    let palette: AppPalette

    /// The appearance the app's look is computed for.
    var appearance: AppAppearance { AppAppearance(scheme) }
    /// The style's accent, used for tints, links, and highlights.
    var accent: Color { AppLook.accent(appearance, palette: palette).color() }
    /// The style's second color (its alt orb, fully opaque), to tell an area from one in the accent.
    var secondaryAccent: Color {
        let orb = AppLook.orb(appearance, index: 1, palette: palette)
        return Color(red: orb.red, green: orb.green, blue: orb.blue)
    }
    /// The fill of cards and rows.
    var cardFill: Color { AppLook.cardFill(appearance, palette: palette).color() }
    /// The border of cards and rows.
    var cardStroke: Color { AppLook.cardStroke(appearance, palette: palette).color() }
}
