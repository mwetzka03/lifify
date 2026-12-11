import Foundation

/// The voice of Lifify's notifications: short, warm, a little cheeky, with one emoji, and always
/// with the fact that matters (what, how much, until when).
///
/// Several wordings of the same notice rotate by a stable seed, so a notice does not read the same
/// every day but stays the same when it is scheduled again for the same day.
public enum NoticeVoice {
    /// Picks one of the variants by a seed that stays the same across launches.
    ///
    /// - Parameters:
    ///   - variants: The wordings to choose from; must not be empty.
    ///   - seed: A stable key, such as the notice ID or the day.
    /// - Returns: The chosen wording, or an empty string without variants.
    public static func pick(_ variants: [String], seed: String) -> String {
        guard !variants.isEmpty else { return "" }
        return variants[Int(stableHash(seed) % UInt64(variants.count))]
    }

    /// A djb2 hash of the seed's UTF-8 bytes; Swift's own `hashValue` changes with every launch.
    static func stableHash(_ seed: String) -> UInt64 {
        seed.utf8.reduce(5_381) { ($0 &* 33) &+ UInt64($1) }
    }
}
