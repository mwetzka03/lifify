import Foundation
import SwiftData

/// One entry of a small relation between records, such as refund → original booking.
@Model
public final class StoredLink {
    @Attribute(.unique) public var rowID: String
    public var kindRaw: String
    public var key: String
    public var value: String

    /// Creates a row. Its identifier combines kind and key.
    public init(kind: LinkKind, key: String, value: String) {
        rowID = "\(kind.rawValue)|\(key)"
        kindRaw = kind.rawValue
        self.key = key
        self.value = value
    }
}

/// The kinds of relations stored in the link table.
public enum LinkKind: String, CaseIterable, Codable, Sendable {
    case refund
    case transferAssignment
    case forecastSkip
    case forecastPeriod
    case matchRejection
    case expenseGroup
    case incomePrimary
    case incomeSecondary
    case incomeEntry
    case budgetAccounts
    case bankCursor
    case bankCurrent
    case dismissedNoticeTemplates
    case challengeDuration
    case challengeActual
    case challengeMembers
    case challengePlanned
    case abstinenceDifficulty
    case abstinenceAwarded
    case abstinenceRelapses
    case abstinenceNotices
    case abstinenceExceptions
    case abstinenceRewardLink
    case rewardPolicy
    /// A shop reward bought by time: the price curve ("linear", "discount", "surcharge"), keyed by reward.
    /// No entry means the reward has a fixed price.
    case rewardTiming
    case reminderSync
    case reminderRecurrence
    case eventRecurrence
    case icon
    case customCategories
    case pinnedChallenges
    case pinnedGroups
    case eventOffer
    /// Cached yearly returns of ETFs. They are loaded again, so no backup carries them.
    case etfReturn
    /// Manual corrections of the ETF detection.
    case etfOverride
    /// Payees whose subscription suggestion was dismissed.
    case subscriptionRejection
    /// Favorite meals. The Health backup carries them as one record.
    case mealFavorites
    /// Reminders whose challenge suggestion was dismissed.
    case recommendationRejection
    /// The milestone ladders the person keeps, by ID.
    case milestoneLadders
    /// When each milestone step was reached, keyed "ladder|threshold".
    case milestoneReached
    /// The last higher price a fixed cost was warned about, keyed by fixed cost.
    case priceIncreaseNotice
    /// The challenges that earn double XP in a week, keyed by week.
    case weeklyBonus
    /// The difficulty of a challenge, keyed by challenge.
    case challengeDifficulty
    /// Earned walking badges by id, with the time each was first reached.
    case stepBadges
    /// The terms of each knock-out in the depot, by the product's ISIN, to value it from its underlying.
    case derivativeTerms
    /// The target share of a depot position in basis points, keyed by ISIN.
    case rebalanceTarget
    /// Bookkeeping of the level system: the highest level paid, and one-time marks.
    case levelRewarded
    /// The payee or IBAN whose new bookings belong to a fixed cost.
    case fixedCostPayee
    /// The IBANs and payee names whose bookings belong to a variable cost.
    case variableBudgetPayees
    /// The IBANs and payee names whose bookings belong to a budget pool.
    case budgetPoolPayees
    /// Bookings that came from a bank notice and wait for their bank import to fill them in.
    case noticeBooking
    /// A checking-account debit that funds a PayPal payment, keyed by debit, valued by payment.
    case payPalPairing
    /// Bookings from an import or a notice the person has not looked at yet.
    case assignmentInbox
    /// Changes made on a simulated day. Never part of a backup.
    case simulatedEffects
    case fastFoodReward
    /// The yearly cost ratio (TER) of a fund in percent, entered by hand, keyed by ISIN.
    case fundCostRatio
    /// A person's share of a split expense, keyed by the debt's ID, value `entryID|cents`.
    case splitShare
    /// A repayment booking of a split share, keyed by the booking's ID, value the debt's ID.
    case debtRepayment
    /// What an abstinence saves: price of one unit and how long it lasts, keyed by challenge.
    case abstinenceSavings
    /// The shop reward Lifify keeps for an abstinence's exception, keyed by challenge, value reward ID.
    case abstinenceExceptionOffer
    /// A weekly challenge's own goal per week, keyed by challenge, value the count.
    case weeklyTarget
    /// How many exceptions an abstinence allows, keyed by challenge, value "count/week" or "count/month".
    case abstinenceExceptionLimit
    /// Home notices closed with their x, keyed by notice occurrence, value the day key of closing.
    case dismissedNotice
    /// Bank notices since the last import of an account, for the Home reminder to import; keyed by
    /// account, value JSON with the bank, the last notice, the count, the last close, and the last import.
    case importReminder

    public static let financeRecords: [LinkKind] = [
        .refund, .transferAssignment, .forecastSkip, .forecastPeriod, .matchRejection,
        .budgetAccounts, .bankCursor, .bankCurrent, .dismissedNoticeTemplates, .subscriptionRejection, .etfOverride,
        .fixedCostPayee, .variableBudgetPayees, .budgetPoolPayees, .noticeBooking, .payPalPairing,
        .priceIncreaseNotice, .rebalanceTarget, .derivativeTerms, .fundCostRatio,
        .splitShare, .debtRepayment, .importReminder
    ]
    public static let challengeRecords: [LinkKind] = [.pinnedChallenges, .pinnedGroups, .eventOffer, .fastFoodReward, .recommendationRejection,
        .milestoneLadders, .milestoneReached, .levelRewarded, .weeklyBonus, .challengeDifficulty, .stepBadges,
        .abstinenceSavings, .abstinenceExceptionOffer, .weeklyTarget, .abstinenceExceptionLimit, .dismissedNotice,
        .rewardTiming]
    /// Temporary developer data that a backup must never carry.
    public static let neverBackedUp: Set<LinkKind> = [.simulatedEffects, .etfReturn, .assignmentInbox]
}

/// Reads and writes the finance relations. Reads come from memory after the first load.
@MainActor
public enum LinkTable {
    public static let backupType = "financeLink"
    public static let challengeBackupType = "challengeLink"
    private static var cached: [LinkKind: [String: String]] = [:]
    /// Kinds that moved into their own model; reads and writes go there.
    private static var bridges: [LinkKind: LinkBridge] = [:]
    /// Changes with every write, so derived lookups know when to rebuild.
    public private(set) static var revision = 0

    /// Drops the in-memory copy, also of the keyed records.
    public static func clearCache() {
        cached = [:]
        RecordTable.clearCache()
        revision &+= 1
    }

    /// Counts a write to a keyed record, so derived lookups rebuild as after a link write.
    static func noteChange() {
        revision &+= 1
    }

    /// Routes a kind to its own model. Registered once when the app starts.
    public static func bridge(_ kind: LinkKind, _ bridge: LinkBridge) {
        bridges[kind] = bridge
    }

    /// Whether a kind is stored in its own model.
    public static func isBridged(_ kind: LinkKind) -> Bool {
        bridges[kind] != nil
    }

    /// Returns all entries of a kind.
    public static func map(_ kind: LinkKind) -> [String: String] {
        if let bridge = bridges[kind] { return bridge.read() }
        if let values = cached[kind] { return values }
        let raw = kind.rawValue
        let rows = LififyDatabase.rows(FetchDescriptor<StoredLink>(predicate: #Predicate { $0.kindRaw == raw }))
        let values = Dictionary(rows.map { ($0.key, $0.value) }, uniquingKeysWith: { first, _ in first })
        cached[kind] = values
        return values
    }

    /// Replaces all entries of a kind and writes only what changed.
    public static func replace(_ kind: LinkKind, with values: [String: String]) {
        if let bridge = bridges[kind] { return bridge.write(values) }
        let current = map(kind)
        guard current != values else { return }
        cached[kind] = values
        revision &+= 1
        guard let context = LififyDatabase.sideContext else { return }
        let raw = kind.rawValue
        let rows = (try? context.fetch(FetchDescriptor<StoredLink>(predicate: #Predicate { $0.kindRaw == raw }))) ?? []
        var seen = Set<String>()
        for row in rows {
            if let value = values[row.key] {
                // An unchanged row is left alone, so it adds nothing to the persistent history.
                assignIfChanged(row, \.value, value)
                seen.insert(row.key)
            } else {
                context.delete(row)
            }
        }
        for (key, value) in values where !seen.contains(key) {
            context.insert(StoredLink(kind: kind, key: key, value: value))
        }
        LififyDatabase.saveSide()
    }

    /// Sets or removes one entry.
    public static func set(_ kind: LinkKind, key: String, value: String?) {
        var values = map(kind)
        values[key] = value
        replace(kind, with: values)
    }

    /// Removes all entries of a kind.
    public static func clear(_ kind: LinkKind) {
        replace(kind, with: [:])
    }

    /// Exports the entries that belong in a backup.
    public static func exportRecords() -> [BackupRecord] {
        records(LinkKind.financeRecords, type: backupType) + records(LinkKind.challengeRecords, type: challengeBackupType)
    }

    /// Builds backup records for the given kinds.
    private static func records(_ kinds: [LinkKind], type: String) -> [BackupRecord] {
        kinds.flatMap { kind in
            map(kind).map { key, value in
                BackupRecord(type: type, id: UUID(), strings: [kind.rawValue, key, value])
            }
        }
    }

    /// Decodes all entries of a kind from JSON.
    public static func decoded<T: Decodable>(_ kind: LinkKind, as type: T.Type) -> [String: T] {
        map(kind).compactMapValues { try? JSONDecoder().decode(T.self, from: Data($0.utf8)) }
    }

    /// Encodes values as JSON text.
    public static func encoded<T: Encodable>(_ values: [String: T]) -> [String: String] {
        values.compactMapValues { StableJSON.string($0) }
    }

    /// Encodes and stores all entries of a kind.
    public static func replaceEncoded<T: Encodable>(_ kind: LinkKind, with values: [String: T]) {
        replace(kind, with: encoded(values))
    }

    /// Restores one entry from a backup.
    public static func restore(_ record: BackupRecord) {
        guard record.strings.count == 3, let kind = LinkKind(rawValue: record.strings[0]) else { return }
        set(kind, key: record.strings[1], value: record.strings[2])
    }
}
