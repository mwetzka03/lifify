import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftUI

/// Shared surface values.
enum AppSurface {
    static var canvas: Color { Color(.systemGroupedBackground) }
    static var card: Color { Color(.secondarySystemGroupedBackground) }
}

/// The resolved light or dark look.
enum AppAppearance: String, Equatable, CaseIterable {
    case light
    case dark

    init(_ scheme: ColorScheme) {
        self = scheme == .dark ? .dark : .light
    }
}

/// A color as plain components.
struct AppColor: Equatable {
    var red: Double
    var green: Double
    var blue: Double
    var opacity: Double

    var brightness: Double { ((red + green + blue) / 3) * opacity }

    /// Converts to a SwiftUI color.
    func color() -> Color {
        Color(red: red, green: green, blue: blue).opacity(opacity)
    }
}

/// Four hues. Appearance still chooses light or dark, including System.
enum AppPalette: String, CaseIterable, Identifiable {
    case green
    case blue
    case bordeaux
    case violet
    /// Obsidian ash, antique brass, and ivory vapor.
    case brass
    /// Midnight, mint, and ice blue.
    case polar
    /// Coral, peach, and warm sand.
    case sunset
    /// Violet, pink, and teal, like the northern lights in a gradient.
    case aurora

    static let storageKey = "appPalette"
    var id: String { rawValue }

    var label: String {
        switch self {
        // The stored values stay "green", "blue", and "violet", so saved choices and backups keep working.
        case .green: Strings.General.jade
        case .blue: Strings.General.ocean
        case .bordeaux: Strings.General.bordeaux
        case .violet: Strings.General.amethyst
        case .brass: Strings.General.brass
        case .polar: Strings.General.polarLight
        case .sunset: Strings.General.sunset
        case .aurora: Strings.General.aurora
        }
    }

    /// The stored value of the "Random" choice; it is no palette itself.
    static let randomRaw = "random"

    /// The palette "Random" shows during this app run, picked once at launch.
    static let launchPick: AppPalette = allCases.randomElement() ?? .green

    /// Reads a stored palette; "Random" gives this run's pick, an unknown value the green one.
    static func resolved(_ raw: String) -> AppPalette {
        if raw == randomRaw { return launchPick }
        return AppPalette(rawValue: raw) ?? .green
    }
}

/// Light and dark each have their own paint. Every palette keeps that split.
enum AppLook {
    /// The canvas's top color.
    static func canvasTop(_ appearance: AppAppearance, palette: AppPalette = .green) -> AppColor {
        paint(palette).canvasTop(appearance)
    }

    /// The canvas's bottom color.
    static func canvasBottom(_ appearance: AppAppearance, palette: AppPalette = .green) -> AppColor {
        paint(palette).canvasBottom(appearance)
    }

    /// A background orb's color.
    static func orb(_ appearance: AppAppearance, index: Int, palette: AppPalette = .green) -> AppColor {
        paint(palette).orb(appearance, index: index)
    }

    /// The card fill.
    static func cardFill(_ appearance: AppAppearance, palette: AppPalette = .green) -> AppColor {
        paint(palette).cardFill(appearance)
    }

    /// The card outline.
    static func cardStroke(_ appearance: AppAppearance, palette: AppPalette = .green) -> AppColor {
        paint(palette).cardStroke(appearance)
    }

    /// The accent color.
    static func accent(_ appearance: AppAppearance, palette: AppPalette = .green) -> AppColor {
        paint(palette).accent(appearance)
    }

    /// Says whether light and dark differ for a palette.
    static func modesDiffer(palette: AppPalette = .green) -> Bool {
        let lightTop = canvasTop(.light, palette: palette)
        let darkTop = canvasTop(.dark, palette: palette)
        let lightCard = cardFill(.light, palette: palette)
        let darkCard = cardFill(.dark, palette: palette)
        return lightTop != darkTop
            && lightCard != darkCard
            && lightTop.brightness > 0.75
            && darkTop.brightness < 0.2
            && lightCard.opacity > 0.8
            && darkCard.opacity > 0.8
            && darkCard.brightness < 0.35
            && lightCard.brightness > 0.8
    }

    /// Returns the colors of a palette.
    private static func paint(_ palette: AppPalette) -> PalettePaint {
        switch palette {
        case .green: .green
        case .blue: .blue
        case .bordeaux: .bordeaux
        case .violet: .violet
        case .brass: .brass
        case .polar: .polar
        case .sunset: .sunset
        case .aurora: .aurora
        }
    }
}

/// The colors of one palette.
private struct PalettePaint {
    var lightTop: AppColor
    var darkTop: AppColor
    var lightBottom: AppColor
    var darkBottom: AppColor
    var lightOrb: AppColor
    var lightOrbAlt: AppColor
    var darkOrb: AppColor
    var darkOrbAlt: AppColor
    var lightCard: AppColor
    var darkCard: AppColor
    var lightStroke: AppColor
    var darkStroke: AppColor
    var lightAccent: AppColor
    var darkAccent: AppColor

    /// The canvas's top color.
    func canvasTop(_ appearance: AppAppearance) -> AppColor {
        appearance == .light ? lightTop : darkTop
    }

    /// The canvas's bottom color.
    func canvasBottom(_ appearance: AppAppearance) -> AppColor {
        appearance == .light ? lightBottom : darkBottom
    }

    /// A background orb's color.
    func orb(_ appearance: AppAppearance, index: Int) -> AppColor {
        if appearance == .light { return index == 0 ? lightOrb : lightOrbAlt }
        return index == 0 ? darkOrb : darkOrbAlt
    }

    /// The card fill.
    func cardFill(_ appearance: AppAppearance) -> AppColor {
        appearance == .light ? lightCard : darkCard
    }

    /// The card outline.
    func cardStroke(_ appearance: AppAppearance) -> AppColor {
        appearance == .light ? lightStroke : darkStroke
    }

    /// The accent color.
    func accent(_ appearance: AppAppearance) -> AppColor {
        appearance == .light ? lightAccent : darkAccent
    }

    static let green = PalettePaint(
        lightTop: AppColor(red: 0.78, green: 0.94, blue: 0.86, opacity: 1),
        darkTop: AppColor(red: 0.04, green: 0.10, blue: 0.09, opacity: 1),
        lightBottom: AppColor(red: 0.99, green: 0.91, blue: 0.82, opacity: 1),
        darkBottom: AppColor(red: 0.05, green: 0.06, blue: 0.11, opacity: 1),
        lightOrb: AppColor(red: 0.42, green: 0.82, blue: 0.60, opacity: 0.55),
        lightOrbAlt: AppColor(red: 0.98, green: 0.68, blue: 0.48, opacity: 0.42),
        darkOrb: AppColor(red: 0.10, green: 0.48, blue: 0.34, opacity: 0.75),
        darkOrbAlt: AppColor(red: 0.55, green: 0.32, blue: 0.12, opacity: 0.50),
        lightCard: AppColor(red: 0.98, green: 0.99, blue: 0.97, opacity: 0.94),
        darkCard: AppColor(red: 0.16, green: 0.22, blue: 0.20, opacity: 0.94),
        lightStroke: AppColor(red: 1, green: 1, blue: 1, opacity: 0.85),
        darkStroke: AppColor(red: 0.62, green: 0.88, blue: 0.72, opacity: 0.28),
        lightAccent: AppColor(red: 0.12, green: 0.58, blue: 0.38, opacity: 1),
        darkAccent: AppColor(red: 0.49, green: 0.86, blue: 0.66, opacity: 1)
    )

    static let blue = PalettePaint(
        lightTop: AppColor(red: 0.78, green: 0.88, blue: 0.96, opacity: 1),
        darkTop: AppColor(red: 0.04, green: 0.07, blue: 0.12, opacity: 1),
        lightBottom: AppColor(red: 0.90, green: 0.93, blue: 0.99, opacity: 1),
        darkBottom: AppColor(red: 0.05, green: 0.06, blue: 0.14, opacity: 1),
        lightOrb: AppColor(red: 0.45, green: 0.68, blue: 0.92, opacity: 0.50),
        lightOrbAlt: AppColor(red: 0.62, green: 0.78, blue: 0.96, opacity: 0.40),
        darkOrb: AppColor(red: 0.12, green: 0.32, blue: 0.58, opacity: 0.75),
        darkOrbAlt: AppColor(red: 0.20, green: 0.36, blue: 0.62, opacity: 0.50),
        lightCard: AppColor(red: 0.96, green: 0.98, blue: 0.99, opacity: 0.94),
        darkCard: AppColor(red: 0.14, green: 0.18, blue: 0.24, opacity: 0.94),
        lightStroke: AppColor(red: 1, green: 1, blue: 1, opacity: 0.85),
        darkStroke: AppColor(red: 0.62, green: 0.76, blue: 0.92, opacity: 0.28),
        lightAccent: AppColor(red: 0.16, green: 0.40, blue: 0.72, opacity: 1),
        darkAccent: AppColor(red: 0.55, green: 0.74, blue: 0.95, opacity: 1)
    )

    /// Arterial nocturne (#890105), petal inertia (#FEEAF6), and bleached bone (#F6F5E1): petal and
    /// bone surfaces with a deep red glow in light mode, near-black red with a lighter red accent in
    /// dark mode, where the pure #890105 would be too dark for text.
    static let bordeaux = PalettePaint(
        lightTop: AppColor(red: 0.996, green: 0.918, blue: 0.965, opacity: 1),
        darkTop: AppColor(red: 0.13, green: 0.02, blue: 0.03, opacity: 1),
        lightBottom: AppColor(red: 0.965, green: 0.961, blue: 0.882, opacity: 1),
        darkBottom: AppColor(red: 0.09, green: 0.03, blue: 0.04, opacity: 1),
        lightOrb: AppColor(red: 0.537, green: 0.004, blue: 0.020, opacity: 0.40),
        lightOrbAlt: AppColor(red: 0.85, green: 0.55, blue: 0.62, opacity: 0.35),
        darkOrb: AppColor(red: 0.537, green: 0.004, blue: 0.020, opacity: 0.75),
        darkOrbAlt: AppColor(red: 0.40, green: 0.05, blue: 0.10, opacity: 0.50),
        lightCard: AppColor(red: 1.0, green: 0.975, blue: 0.985, opacity: 0.94),
        darkCard: AppColor(red: 0.22, green: 0.09, blue: 0.10, opacity: 0.94),
        lightStroke: AppColor(red: 1, green: 1, blue: 1, opacity: 0.85),
        darkStroke: AppColor(red: 0.996, green: 0.918, blue: 0.965, opacity: 0.22),
        lightAccent: AppColor(red: 0.537, green: 0.004, blue: 0.020, opacity: 1),
        darkAccent: AppColor(red: 0.94, green: 0.48, blue: 0.50, opacity: 1)
    )

    static let violet = PalettePaint(
        lightTop: AppColor(red: 0.90, green: 0.84, blue: 0.96, opacity: 1),
        darkTop: AppColor(red: 0.08, green: 0.05, blue: 0.12, opacity: 1),
        lightBottom: AppColor(red: 0.94, green: 0.88, blue: 0.98, opacity: 1),
        darkBottom: AppColor(red: 0.07, green: 0.05, blue: 0.11, opacity: 1),
        lightOrb: AppColor(red: 0.55, green: 0.38, blue: 0.82, opacity: 0.45),
        lightOrbAlt: AppColor(red: 0.72, green: 0.55, blue: 0.90, opacity: 0.38),
        darkOrb: AppColor(red: 0.32, green: 0.16, blue: 0.55, opacity: 0.75),
        darkOrbAlt: AppColor(red: 0.28, green: 0.14, blue: 0.42, opacity: 0.50),
        lightCard: AppColor(red: 0.97, green: 0.96, blue: 0.99, opacity: 0.94),
        darkCard: AppColor(red: 0.18, green: 0.15, blue: 0.24, opacity: 0.94),
        lightStroke: AppColor(red: 1, green: 1, blue: 1, opacity: 0.85),
        darkStroke: AppColor(red: 0.76, green: 0.64, blue: 0.92, opacity: 0.28),
        lightAccent: AppColor(red: 0.36, green: 0.22, blue: 0.62, opacity: 1),
        darkAccent: AppColor(red: 0.72, green: 0.58, blue: 0.92, opacity: 1)
    )

    /// Obsidian ash (#222222), antique brass (#CAC426), and ivory vapor (#FFFEEC). The light accent
    /// is a deeper brass, since the pure brass is too pale for text on ivory.
    static let brass = PalettePaint(
        lightTop: AppColor(red: 1.0, green: 0.996, blue: 0.925, opacity: 1),
        darkTop: AppColor(red: 0.133, green: 0.133, blue: 0.133, opacity: 1),
        lightBottom: AppColor(red: 0.97, green: 0.96, blue: 0.84, opacity: 1),
        darkBottom: AppColor(red: 0.10, green: 0.10, blue: 0.09, opacity: 1),
        lightOrb: AppColor(red: 0.79, green: 0.77, blue: 0.15, opacity: 0.45),
        lightOrbAlt: AppColor(red: 0.90, green: 0.88, blue: 0.55, opacity: 0.40),
        darkOrb: AppColor(red: 0.62, green: 0.60, blue: 0.12, opacity: 0.60),
        darkOrbAlt: AppColor(red: 0.36, green: 0.35, blue: 0.10, opacity: 0.50),
        lightCard: AppColor(red: 1.0, green: 0.998, blue: 0.96, opacity: 0.94),
        darkCard: AppColor(red: 0.19, green: 0.19, blue: 0.17, opacity: 0.94),
        lightStroke: AppColor(red: 1, green: 1, blue: 1, opacity: 0.85),
        darkStroke: AppColor(red: 0.79, green: 0.77, blue: 0.15, opacity: 0.30),
        lightAccent: AppColor(red: 0.50, green: 0.48, blue: 0.06, opacity: 1),
        darkAccent: AppColor(red: 0.79, green: 0.77, blue: 0.15, opacity: 1)
    )

    /// Midnight blue, mint, and ice blue: icy light surfaces with a deep teal accent, a midnight
    /// night sky with a mint glow in dark mode.
    static let polar = PalettePaint(
        lightTop: AppColor(red: 0.86, green: 0.95, blue: 0.98, opacity: 1),
        darkTop: AppColor(red: 0.03, green: 0.06, blue: 0.13, opacity: 1),
        lightBottom: AppColor(red: 0.90, green: 0.98, blue: 0.95, opacity: 1),
        darkBottom: AppColor(red: 0.02, green: 0.09, blue: 0.12, opacity: 1),
        lightOrb: AppColor(red: 0.42, green: 0.88, blue: 0.76, opacity: 0.45),
        lightOrbAlt: AppColor(red: 0.55, green: 0.78, blue: 0.95, opacity: 0.40),
        darkOrb: AppColor(red: 0.12, green: 0.60, blue: 0.50, opacity: 0.65),
        darkOrbAlt: AppColor(red: 0.10, green: 0.25, blue: 0.55, opacity: 0.55),
        lightCard: AppColor(red: 0.97, green: 0.99, blue: 1.0, opacity: 0.94),
        darkCard: AppColor(red: 0.10, green: 0.16, blue: 0.22, opacity: 0.94),
        lightStroke: AppColor(red: 1, green: 1, blue: 1, opacity: 0.85),
        darkStroke: AppColor(red: 0.55, green: 0.95, blue: 0.82, opacity: 0.26),
        lightAccent: AppColor(red: 0.04, green: 0.50, blue: 0.48, opacity: 1),
        darkAccent: AppColor(red: 0.48, green: 0.94, blue: 0.80, opacity: 1)
    )

    /// Coral, peach, and warm sand: a warm evening light; dark mode is a deep dusk with a coral glow.
    static let sunset = PalettePaint(
        lightTop: AppColor(red: 1.0, green: 0.86, blue: 0.78, opacity: 1),
        darkTop: AppColor(red: 0.14, green: 0.06, blue: 0.08, opacity: 1),
        lightBottom: AppColor(red: 0.99, green: 0.94, blue: 0.84, opacity: 1),
        darkBottom: AppColor(red: 0.08, green: 0.05, blue: 0.10, opacity: 1),
        lightOrb: AppColor(red: 1.0, green: 0.50, blue: 0.42, opacity: 0.42),
        lightOrbAlt: AppColor(red: 1.0, green: 0.74, blue: 0.45, opacity: 0.40),
        darkOrb: AppColor(red: 0.75, green: 0.26, blue: 0.22, opacity: 0.62),
        darkOrbAlt: AppColor(red: 0.62, green: 0.38, blue: 0.12, opacity: 0.50),
        lightCard: AppColor(red: 1.0, green: 0.98, blue: 0.96, opacity: 0.94),
        darkCard: AppColor(red: 0.22, green: 0.13, blue: 0.14, opacity: 0.94),
        lightStroke: AppColor(red: 1, green: 1, blue: 1, opacity: 0.85),
        darkStroke: AppColor(red: 1.0, green: 0.62, blue: 0.52, opacity: 0.26),
        lightAccent: AppColor(red: 0.80, green: 0.30, blue: 0.22, opacity: 1),
        darkAccent: AppColor(red: 1.0, green: 0.56, blue: 0.46, opacity: 1)
    )

    /// The aurora gradient: violet and pink over teal, on lavender in light mode and deep indigo in
    /// dark mode; the accent is a pink violet that reads on both.
    static let aurora = PalettePaint(
        lightTop: AppColor(red: 0.93, green: 0.86, blue: 0.99, opacity: 1),
        darkTop: AppColor(red: 0.07, green: 0.04, blue: 0.16, opacity: 1),
        lightBottom: AppColor(red: 0.84, green: 0.96, blue: 0.97, opacity: 1),
        darkBottom: AppColor(red: 0.02, green: 0.09, blue: 0.13, opacity: 1),
        lightOrb: AppColor(red: 0.95, green: 0.48, blue: 0.80, opacity: 0.40),
        lightOrbAlt: AppColor(red: 0.30, green: 0.85, blue: 0.85, opacity: 0.40),
        darkOrb: AppColor(red: 0.55, green: 0.20, blue: 0.70, opacity: 0.68),
        darkOrbAlt: AppColor(red: 0.05, green: 0.55, blue: 0.58, opacity: 0.55),
        lightCard: AppColor(red: 0.99, green: 0.97, blue: 1.0, opacity: 0.94),
        darkCard: AppColor(red: 0.15, green: 0.12, blue: 0.25, opacity: 0.94),
        lightStroke: AppColor(red: 1, green: 1, blue: 1, opacity: 0.85),
        darkStroke: AppColor(red: 0.85, green: 0.62, blue: 0.98, opacity: 0.26),
        lightAccent: AppColor(red: 0.62, green: 0.20, blue: 0.68, opacity: 1),
        darkAccent: AppColor(red: 0.90, green: 0.58, blue: 0.98, opacity: 1)
    )
}

/// The app's background.
struct AppPlayfulCanvas: View {
    @AppStyle private var style

    var body: some View {
        let appearance = style.appearance
        let palette = style.palette
        ZStack {
            LinearGradient(
                colors: [
                    AppLook.canvasTop(appearance, palette: palette).color(),
                    AppLook.canvasBottom(appearance, palette: palette).color()
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(AppLook.orb(appearance, index: 0, palette: palette).color())
                .frame(width: 280, height: 280)
                .blur(radius: 24)
                .offset(x: -140, y: -260)
            Circle()
                .fill(AppLook.orb(appearance, index: 1, palette: palette).color())
                .frame(width: 260, height: 260)
                .blur(radius: 36)
                .offset(x: 170, y: 320)
            // A small glow of the style color in the middle keeps long pages from looking flat.
            Circle()
                .fill(style.accent.opacity(appearance == .light ? 0.10 : 0.16))
                .frame(width: 180, height: 180)
                .blur(radius: 50)
                .offset(x: 150, y: -40)
        }
        .ignoresSafeArea()
    }
}

/// Shared surface modifiers.
extension View {
    /// Applies the app's background.
    func appCanvas() -> some View {
        background(AppPlayfulCanvas())
    }

    /// Applies a tinted plate.
    func appTintedPlate(radius: CGFloat = 14) -> some View {
        background(AppTintedPlate(radius: radius))
    }

    /// Applies a tinted capsule.
    func appTintedCapsule() -> some View {
        background(AppTintedCapsuleFill())
    }

    /// Tinted page. The fill follows the chosen style.
    func appGlassCanvas() -> some View {
        background(AppPlayfulCanvas())
    }

    /// Styles a list.
    func appGlassList() -> some View {
        self
            .scrollContentBackground(.hidden)
            .listStyle(.insetGrouped)
            .background { AppPlayfulCanvas() }
            .appAccentTint()
    }

    /// Styles a list row.
    func appGlassRow() -> some View {
        modifier(AppGlassRowModifier())
    }

    /// One shared card. The first row rounds the top, the last row rounds the bottom.
    func appJoinedCard(_ edge: ListCardEdge) -> some View {
        modifier(AppJoinedCardModifier(edge: edge))
    }

    /// Links, pickers, and the tab bar follow the selected style instead of system blue.
    func appAccentTint() -> some View {
        modifier(AppAccentTintModifier())
    }

    /// Uses the accent as foreground.
    func appAccentForeground() -> some View {
        modifier(AppAccentForegroundModifier())
    }

    /// Applies a glass card.
    func appGlassCard(radius: CGFloat = 22) -> some View {
        modifier(AppGlassCardModifier(radius: radius))
    }

    /// Marks a tile that starts something (open a page, create, start a flow): a wash and outline in
    /// the style color and a soft glow, so actions stand out from cards that only show figures.
    func appActionTile(radius: CGFloat = 18) -> some View {
        modifier(AppActionTileModifier(radius: radius))
    }

    /// A filled capsule in the style color for the one action inside a card, such as "Buy in the shop".
    func appActionCapsule() -> some View {
        modifier(AppActionCapsuleModifier())
    }

    /// Applies a text role.
    func appText(_ role: AppTextRole) -> some View {
        font(AppChrome.font(role))
    }

    /// Gives a floating control its glass: real Liquid Glass that reacts to touch from iOS 26, and a
    /// thin material with a hairline before, so older systems keep today's look.
    @ViewBuilder
    func liquidGlassSurface(prominent: Bool = false) -> some View {
        controlGlass(in: Capsule(), strokeOpacity: prominent ? 0.22 : 0.12)
    }

    /// The same control glass as a circle, or as a capsule when `circle` is false.
    @ViewBuilder
    func boundedBubble(circle: Bool = false) -> some View {
        if circle {
            controlGlass(in: Circle(), strokeOpacity: 0.22)
        } else {
            liquidGlassSurface()
        }
    }

    /// Control glass in any shape; the fallback strokes the edge, which system glass draws itself.
    @ViewBuilder
    private func controlGlass<S: InsettableShape>(in shape: S, strokeOpacity: Double) -> some View {
        if #available(iOS 26.0, *) {
            self
                .foregroundStyle(.primary)
                .glassEffect(.regular.interactive(), in: shape)
        } else {
            self
                .foregroundStyle(.primary)
                .background(.ultraThinMaterial, in: shape)
                .overlay { shape.strokeBorder(Color.primary.opacity(strokeOpacity)) }
                .clipShape(shape)
        }
    }
}

/// Where a row sits inside one shared card.
struct ListCardEdge: Equatable {
    var roundsTop: Bool
    var roundsBottom: Bool

    static let single = ListCardEdge(roundsTop: true, roundsBottom: true)
    static let top = ListCardEdge(roundsTop: true, roundsBottom: false)
    static let middle = ListCardEdge(roundsTop: false, roundsBottom: false)
    static let bottom = ListCardEdge(roundsTop: false, roundsBottom: true)

    /// Finds a row's position in a joined card.
    static func edge(index: Int, count: Int) -> ListCardEdge {
        if count <= 1 { return .single }
        if index <= 0 { return .top }
        if index >= count - 1 { return .bottom }
        return .middle
    }
}

/// The list row style.
private struct AppGlassRowModifier: ViewModifier {
    @AppStyle private var style

    func body(content: Content) -> some View {
        content.listRowBackground(
            style.cardFill
        )
    }
}

/// Joins list rows into one card.
private struct AppJoinedCardModifier: ViewModifier {
    var edge: ListCardEdge

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { AppJoinedCardFill(edge: edge) }
            .overlay(alignment: .bottom) {
                if !edge.roundsBottom {
                    Divider().padding(.leading, 44)
                }
            }
            .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}

/// The fill of a joined card.
private struct AppJoinedCardFill: View {
    var edge: ListCardEdge
    @AppStyle private var style

    var body: some View {
        let radius: CGFloat = 16
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: edge.roundsTop ? radius : 0,
            bottomLeadingRadius: edge.roundsBottom ? radius : 0,
            bottomTrailingRadius: edge.roundsBottom ? radius : 0,
            topTrailingRadius: edge.roundsTop ? radius : 0,
            style: .continuous
        )
        shape.fill(style.cardFill)
    }
}

/// The tinted plate.
private struct AppTintedPlate: View {
    var radius: CGFloat
    @AppStyle private var style

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius + 2, style: .continuous)
        return shape.fill(style.cardFill)
            .overlay(shape.strokeBorder(LinearGradient(
                colors: [style.cardStroke, style.accent.opacity(0.14)],
                startPoint: .top,
                endPoint: .bottom
            ), lineWidth: 1))
    }
}

/// The tinted capsule.
private struct AppTintedCapsuleFill: View {
    @AppStyle private var style

    var body: some View {
        let fill = style.cardFill
        let stroke = style.cardStroke
        return Capsule().fill(fill).overlay { Capsule().strokeBorder(stroke, lineWidth: 1) }
    }
}

/// Applies the accent tint.
private struct AppAccentTintModifier: ViewModifier {
    @AppStyle private var style

    func body(content: Content) -> some View {
        content.tint(style.accent)
    }
}

/// Applies the accent foreground.
private struct AppAccentForegroundModifier: ViewModifier {
    @AppStyle private var style

    func body(content: Content) -> some View {
        content.foregroundStyle(style.accent)
    }
}

/// The glass card.
private struct AppGlassCardModifier: ViewModifier {
    var radius: CGFloat
    @AppStyle private var style

    func body(content: Content) -> some View {
        let light = style.appearance == .light
        let accent = style.accent
        let shape = RoundedRectangle(cornerRadius: radius + 2, style: .continuous)
        content
            .background {
                // A faint wash of the style color from the top corner makes cards feel warm, not grey.
                shape.fill(style.cardFill)
                    .overlay(shape.fill(LinearGradient(
                        colors: [accent.opacity(light ? 0.07 : 0.10), .clear],
                        startPoint: .topLeading,
                        endPoint: .center
                    )))
            }
            .overlay(shape.strokeBorder(LinearGradient(
                colors: [style.cardStroke, accent.opacity(light ? 0.16 : 0.22)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ), lineWidth: 1))
            .shadow(color: accent.opacity(light ? 0.12 : 0.0), radius: 16, y: 8)
    }
}

/// The look of an action tile: the card fill under a gradient of the style color, an accent outline,
/// and a glow in the accent.
private struct AppActionTileModifier: ViewModifier {
    var radius: CGFloat
    @AppStyle private var style

    func body(content: Content) -> some View {
        let light = style.appearance == .light
        let accent = style.accent
        let shape = RoundedRectangle(cornerRadius: radius + 2, style: .continuous)
        content
            .labelStyle(ActionIconLabelStyle())
            .background {
                shape.fill(style.cardFill)
                    .overlay(shape.fill(LinearGradient(
                        colors: [accent.opacity(light ? 0.22 : 0.30), accent.opacity(light ? 0.06 : 0.10)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )))
            }
            .overlay(shape.strokeBorder(accent.opacity(light ? 0.45 : 0.55), lineWidth: 1.2))
            .shadow(color: accent.opacity(light ? 0.22 : 0.28), radius: 12, y: 6)
    }
}

/// The filled accent capsule of an action inside a card.
private struct AppActionCapsuleModifier: ViewModifier {
    @AppStyle private var style

    func body(content: Content) -> some View {
        content
            .font(.subheadline.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(style.accent.gradient, in: Capsule())
            .shadow(color: style.accent.opacity(0.3), radius: 6, y: 3)
    }
}

/// A label whose symbol sits in a small filled circle of the style color, as on action tiles.
struct ActionIconLabelStyle: LabelStyle {
    @AppStyle private var style

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 10) {
            configuration.icon
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(style.accent.gradient, in: Circle())
            configuration.title
                .fontWeight(.semibold)
        }
    }
}

/// A press that shrinks a tile a little and lets it spring back, so taps feel alive.
struct BouncyPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == BouncyPressStyle {
    /// The springy press of action tiles.
    static var bouncy: BouncyPressStyle { BouncyPressStyle() }
}

/// Reports a card's height to its pair.
private struct PairHeightPreference: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// Carries the shared height of a pair.
private struct PairRowHeightKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

/// Access to the pair height.
extension EnvironmentValues {
    var pairRowHeight: CGFloat {
        get { self[PairRowHeightKey.self] }
        set { self[PairRowHeightKey.self] = newValue }
    }
}

/// Cards two per row with equal height; an odd last card takes the whole row.
struct PairedCards<Item, Card: View>: View {
    let items: [Item]
    var spacing: CGFloat = 10
    @ViewBuilder let card: (Item) -> Card

    var body: some View {
        let pairCount = items.count - items.count % 2
        VStack(spacing: spacing) {
            ForEach(Array(stride(from: 0, to: pairCount, by: 2)), id: \.self) { start in
                EqualHeightPair(spacing: spacing) {
                    card(items[start])
                    card(items[start + 1])
                }
            }
            if let last = items.last, CardBoard.spansFullWidth(index: items.count - 1, count: items.count) {
                card(last)
            }
        }
    }
}

/// Two cards in one row grow to the taller card. The measurement is the content, before that stretch.
struct EqualHeightPair<Content: View>: View {
    var spacing: CGFloat = 10
    @ViewBuilder var content: () -> Content
    @State private var height: CGFloat = 0

    var body: some View {
        HStack(alignment: .top, spacing: spacing) {
            content()
        }
        .environment(\.pairRowHeight, height)
        .onPreferenceChange(PairHeightPreference.self) { newValue in
            guard newValue > 1, abs(newValue - height) > 0.5 else { return }
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { height = newValue }
        }
    }
}

/// Equal-height card helpers.
extension View {
    /// Makes both cards of a pair equally high.
    func equalPairCard(radius: CGFloat = 18) -> some View {
        modifier(EqualPairCardModifier(radius: radius))
    }
}

/// The equal-height card.
private struct EqualPairCardModifier: ViewModifier {
    var radius: CGFloat
    @Environment(\.pairRowHeight) private var rowHeight

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background {
                GeometryReader { geo in
                    Color.clear.preference(key: PairHeightPreference.self, value: geo.size.height)
                }
            }
            .frame(maxWidth: .infinity, minHeight: rowHeight > 0 ? rowHeight : nil, alignment: .topLeading)
            .appGlassCard(radius: radius)
    }
}

/// A form whose rows use the card color of the chosen style, never the plain system color.
///
/// The row style sits on a group around the content, so it reaches every section; a row that sets
/// its own background keeps it.
struct AppForm<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        Form {
            Group { content }
                .appGlassRow()
        }
        .appGlassList()
    }
}
