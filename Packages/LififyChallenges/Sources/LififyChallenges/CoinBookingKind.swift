import Foundation
import LififyCore

/// What a coin booking was for, so the wallet can name and mark each one.
public enum CoinBookingKind: String, CaseIterable, Sendable {
    case milestone, abstinence, challenge, levelUp, shop, birthday, other

    /// The name before the colon in the wallet.
    public var label: String {
        switch self {
        case .milestone: L("Meilenstein", "Milestone")
        case .abstinence: L("Abstinenz", "Abstinence")
        case .challenge: L("Challenge", "Challenge")
        case .levelUp: L("Levelaufstieg", "Level up")
        case .shop: L("Shop", "Shop")
        case .birthday: L("Geburtstag", "Birthday")
        case .other: L("Sonstiges", "Other")
        }
    }

    /// The SF Symbol of the kind.
    public var symbol: String {
        switch self {
        case .milestone: "flag.checkered"
        case .abstinence: "hourglass"
        case .challenge: "checkmark.circle.fill"
        case .levelUp: "arrow.up.circle.fill"
        case .shop: "cart.fill"
        case .birthday: "gift.fill"
        case .other: "circle.fill"
        }
    }
}

/// One wallet line: the kind and the message after the colon.
public struct CoinBookingLine: Equatable, Sendable {
    public let kind: CoinBookingKind
    public let message: String

    public init(kind: CoinBookingKind, message: String) {
        self.kind = kind
        self.message = message
    }

    /// The line as the wallet writes it, such as "Abstinenz: Zigaretten · 24 Stunden".
    public var text: String { "\(kind.label): \(message)" }
}

/// Sorts coin bookings into kinds. Bookings carry only a title and a reference, so the kind comes
/// from the reference (a challenge, a check-off, a purchase) and from the fixed title prefixes.
@MainActor
public struct CoinBookingClassifier {
    private let abstinenceIDs: Set<UUID>
    private let completionChallenge: [UUID: UUID]
    private let purchaseIDs: Set<UUID>

    /// - Parameters:
    ///   - challenges: All challenges, to tell abstinence from other challenges.
    ///   - completions: All check-offs, which a check-off booking references.
    ///   - purchaseIDs: The IDs of shop purchases, which a purchase booking references.
    public init(challenges: [ChallengeItem], completions: [ChallengeCompletion], purchaseIDs: Set<UUID>) {
        abstinenceIDs = Set(challenges.filter { $0.category == .abstinence }.map(\.id))
        completionChallenge = Dictionary(completions.map { ($0.id, $0.challengeID) }, uniquingKeysWith: { first, _ in first })
        self.purchaseIDs = purchaseIDs
    }

    /// The kind and message of a booking.
    public func line(for booking: CoinTransaction) -> CoinBookingLine {
        let title = booking.title
        if LevelRewards.level(inTitle: title) != nil {
            return CoinBookingLine(kind: .levelUp, message: Self.levelMessage(title))
        }
        if let (ladder, value) = MilestoneLedger.parts(of: title) {
            return CoinBookingLine(kind: .milestone, message: "\(ladder) · \(value)")
        }
        if let reference = booking.referenceID {
            if let line = referencedLine(reference, title: title, amount: booking.amount) { return line }
        }
        if title == L("Geburtstag", "Birthday") || title == "Geburtstag" || title == "Birthday" {
            return CoinBookingLine(kind: .birthday, message: L("Bonus", "Bonus"))
        }
        return CoinBookingLine(kind: booking.amount < 0 ? .shop : .other, message: title)
    }

    /// The line of a booking that references a challenge, a check-off, or a purchase.
    private func referencedLine(_ reference: UUID, title: String, amount: Int) -> CoinBookingLine? {
        if Self.hasPrefix(title, ["Streak-Freeze: ", "Streak freeze: "]) {
            return CoinBookingLine(kind: .shop, message: "\(L("Streak-Freeze", "Streak freeze")) · \(Self.droppingPrefix(title))")
        }
        if purchaseIDs.contains(reference) { return CoinBookingLine(kind: .shop, message: title) }
        let challengeID = completionChallenge[reference] ?? reference
        if abstinenceIDs.contains(challengeID) {
            return CoinBookingLine(kind: .abstinence, message: Self.abstinenceMessage(title, isDay: completionChallenge[reference] != nil))
        }
        if completionChallenge[reference] != nil { return CoinBookingLine(kind: .challenge, message: title) }
        return nil
    }

    /// "Level 12 erreicht" becomes "Level 12"; a rank line stays as it is.
    static func levelMessage(_ title: String) -> String {
        if title.hasSuffix(" erreicht") { return String(title.dropLast(" erreicht".count)) }
        if title.hasPrefix("Reached level ") { return "Level " + title.dropFirst("Reached level ".count) }
        return title
    }

    /// "Bonus: Zigaretten · 24 Stunden" becomes "Zigaretten · 24 Stunden (Bonus)"; a clean day
    /// names the day, a relapse or correction keeps its word in front.
    static func abstinenceMessage(_ title: String, isDay: Bool) -> String {
        if isDay { return "\(title) · \(L("abstinenter Tag", "clean day"))" }
        if hasPrefix(title, ["Bonus: "]) { return "\(droppingPrefix(title)) (\(L("Bonus", "bonus")))" }
        guard let colon = title.range(of: ": ") else { return title }
        return "\(title[colon.upperBound...]) (\(title[..<colon.lowerBound]))"
    }

    private static func hasPrefix(_ title: String, _ prefixes: [String]) -> Bool {
        prefixes.contains { title.hasPrefix($0) }
    }

    private static func droppingPrefix(_ title: String) -> String {
        guard let colon = title.range(of: ": ") else { return title }
        return String(title[colon.upperBound...])
    }
}
