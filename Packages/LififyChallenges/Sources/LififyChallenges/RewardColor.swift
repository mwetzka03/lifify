import Foundation

/// The two-colour gradient of a reward tile.
///
/// A reward stores it in `RewardItem.colorHex` as `"#RRGGBB,#RRGGBB"` (start, end). Older rewards
/// stored one hex colour: one of the eight former palette colours maps to the gradient of the same
/// place, any other single colour becomes a gradient to a darker shade of itself, and the old
/// default `#C78335` (or an empty or unreadable value) means "pick from the palette by the
/// reward's id", as before. No schema change is needed.
public struct RewardColor: Equatable, Sendable {
    /// The gradient's start colour as `#RRGGBB`.
    public let start: String
    /// The gradient's end colour as `#RRGGBB`.
    public let end: String

    /// Creates a gradient from two hex colours.
    public init(start: String, end: String) {
        self.start = start
        self.end = end
    }

    /// The stored form, `"#RRGGBB,#RRGGBB"`.
    public var stored: String { "\(start),\(end)" }

    /// The eight gradients offered in the reward form, in the hue order of the former palette:
    /// rose, blue, green, amber, violet, teal, orange, indigo.
    public static let palette: [RewardColor] = [
        RewardColor(start: "#F2607B", end: "#B5224A"),
        RewardColor(start: "#4F9BFF", end: "#2756D6"),
        RewardColor(start: "#33D199", end: "#0E8A60"),
        RewardColor(start: "#FFC247", end: "#E5701A"),
        RewardColor(start: "#A57FFF", end: "#6A3DD6"),
        RewardColor(start: "#42D6D6", end: "#16808F"),
        RewardColor(start: "#FF8F45", end: "#D9431F"),
        RewardColor(start: "#7089FF", end: "#3A3FBF")
    ]

    /// The single colours the former palette offered, by the place of their gradient.
    static let legacyPalette = [
        "#C45C6A", "#4F7CAC", "#2F9E7A", "#E09A3E", "#7B61A8", "#3D8B8B", "#D4783A", "#5B6EAE"
    ]

    /// The colour older rewards carry when nothing was chosen; it means "pick by id".
    static let legacyDefault = "#C78335"

    /// Reads a stored value into a gradient.
    ///
    /// - Parameters:
    ///   - stored: The reward's `colorHex`.
    ///   - rewardID: The reward's id, which picks a palette gradient when nothing usable is stored.
    /// - Returns: The gradient to draw.
    public static func resolve(_ stored: String, rewardID: UUID) -> RewardColor {
        let parts = stored.split(separator: ",", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        if parts.count == 2, let first = normalized(parts[0]), let second = normalized(parts[1]) {
            return RewardColor(start: first, end: second)
        }
        guard parts.count == 1, let single = normalized(parts[0]),
              single != legacyDefault else { return paletteGradient(for: rewardID) }
        if let index = legacyPalette.firstIndex(of: single) { return palette[index] }
        return RewardColor(start: single, end: darker(single))
    }

    /// The palette gradient a reward gets without a chosen colour; stable per id.
    public static func paletteGradient(for id: UUID) -> RewardColor {
        var total = 0
        for scalar in id.uuidString.unicodeScalars {
            total = (total + Int(scalar.value)) % palette.count
        }
        return palette[total]
    }

    /// A shade of a colour at 70 % of its brightness.
    static func darker(_ hex: String) -> String {
        guard let rgb = components(hex) else { return hex }
        let scaled = rgb.map { Int((Double($0) * 0.7).rounded()) }
        return String(format: "#%02X%02X%02X", scaled[0], scaled[1], scaled[2])
    }

    /// The red, green, and blue of a colour as 0 to 1, or nil when it is no `#RRGGBB`.
    public static func unitComponents(_ hex: String) -> (red: Double, green: Double, blue: Double)? {
        guard let rgb = components(hex) else { return nil }
        return (Double(rgb[0]) / 255, Double(rgb[1]) / 255, Double(rgb[2]) / 255)
    }

    /// The upper-case `#RRGGBB` of a hex text, or nil when it is not one.
    private static func normalized(_ text: String) -> String? {
        components(text).map { String(format: "#%02X%02X%02X", $0[0], $0[1], $0[2]) }
    }

    /// The 0 to 255 values of a hex text, with or without `#`.
    private static func components(_ text: String) -> [Int]? {
        var hex = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if hex.hasPrefix("#") { hex.removeFirst() }
        guard hex.count == 6, let value = UInt32(hex, radix: 16) else { return nil }
        return [Int((value >> 16) & 0xFF), Int((value >> 8) & 0xFF), Int(value & 0xFF)]
    }
}
