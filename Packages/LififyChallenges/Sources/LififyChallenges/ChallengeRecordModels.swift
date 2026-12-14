import Foundation
import LififyCore
import SwiftData

/// A milestone ladder the person keeps. Was the link kind `milestoneLadders` up to 0.6.0.
@Model
public final class StoredMilestoneLadder: LinkCompatibleRecord {
    @Attribute(.unique) public var ladderID: UUID
    public var kindRaw: String
    public var thresholds: [Int]
    public var isHidden: Bool?
    public var difficultyRaw: String?
    public var name: String?
    public var unit: String?
    public var ownValue: Int?
    public var stepSize: Int?
    public var focusRaw: String?
    public var refreshes: Bool?
    public var challengeID: UUID?
    public var accountIDs: [UUID]?
    public var ownValuePeriod: String?

    public static var linkKind: LinkKind { .milestoneLadders }
    public var recordKey: String { ladderID.uuidString }

    /// Stores a ladder; the key is its ID.
    public init(key: String, value: MilestoneLadder) {
        ladderID = value.id
        kindRaw = value.kind.rawValue
        thresholds = value.thresholds
        update(to: value)
    }

    /// Writes every field of the ladder into the row.
    public func update(to value: MilestoneLadder) {
        kindRaw = value.kind.rawValue
        thresholds = value.thresholds
        isHidden = value.isHidden
        difficultyRaw = value.difficultyRaw
        name = value.name
        unit = value.unit
        ownValue = value.ownValue
        stepSize = value.stepSize
        focusRaw = value.focusRaw
        refreshes = value.refreshes
        challengeID = value.challengeID
        accountIDs = value.accountIDs
        ownValuePeriod = value.ownValuePeriod
    }

    /// The ladder as the app uses it. An unknown kind reads as an own milestone, so it stays visible.
    public var value: MilestoneLadder {
        var ladder = MilestoneLadder(id: ladderID, kind: MilestoneKind(rawValue: kindRaw) ?? .custom)
        ladder.thresholds = thresholds
        ladder.isHidden = isHidden
        ladder.difficultyRaw = difficultyRaw
        ladder.name = name
        ladder.unit = unit
        ladder.ownValue = ownValue
        ladder.stepSize = stepSize
        ladder.focusRaw = focusRaw
        ladder.refreshes = refreshes
        ladder.challengeID = challengeID
        ladder.accountIDs = accountIDs
        ladder.ownValuePeriod = ownValuePeriod
        return ladder
    }
}

/// A reached step of a milestone ladder. Was the link kind `milestoneReached` up to 0.6.0,
/// keyed "ladder|step" with "|period" for a refreshing ladder.
@Model
public final class StoredMilestoneStep: LinkCompatibleRecord {
    @Attribute(.unique) public var recordKey: String
    public var ladderID: UUID?
    public var step: Int
    public var period: String?
    public var reachedAt: Date

    public static var linkKind: LinkKind { .milestoneReached }

    /// Stores a reached step; ladder, step, and period come from the key.
    public init(key: String, value: Date) {
        recordKey = key
        let parts = key.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        ladderID = parts.first.flatMap(UUID.init(uuidString:))
        step = parts.count > 1 ? Int(parts[1]) ?? 0 : 0
        period = parts.count > 2 ? parts[2] : nil
        reachedAt = value
    }

    /// Writes a new day of reaching.
    public func update(to value: Date) {
        reachedAt = value
    }

    /// The day the step was reached.
    public var value: Date { reachedAt }

    /// The day as seconds since 1970, the text 0.6.0 stored.
    public static func linkText(_ value: Date) -> String? {
        String(value.timeIntervalSince1970)
    }

    /// Reads the seconds text of 0.6.0.
    public static func value(fromLinkText text: String, key: String) -> Date? {
        Double(text).map(Date.init(timeIntervalSince1970:))
    }
}

/// An earned walking badge with the day it was first reached. Was the link kind `stepBadges`.
@Model
public final class StoredBadge: LinkCompatibleRecord {
    @Attribute(.unique) public var badgeID: String
    public var earnedAt: Date

    public static var linkKind: LinkKind { .stepBadges }
    public var recordKey: String { badgeID }

    /// Stores an earned badge.
    public init(key: String, value: Date) {
        badgeID = key
        earnedAt = value
    }

    /// Writes a new day of earning.
    public func update(to value: Date) {
        earnedAt = value
    }

    /// The day the badge was earned.
    public var value: Date { earnedAt }

    /// The day as seconds since 1970, the text 0.6.0 stored.
    public static func linkText(_ value: Date) -> String? {
        String(value.timeIntervalSince1970)
    }

    /// Reads the seconds text of 0.6.0.
    public static func value(fromLinkText text: String, key: String) -> Date? {
        Double(text).map(Date.init(timeIntervalSince1970:))
    }
}

/// A relapse of an abstinence challenge. Was part of the link kind `abstinenceRelapses`.
@Model
public final class StoredAbstinenceRelapse: KeyedRecord {
    @Attribute(.unique) public var recordKey: String
    public var challengeKey: String
    public var position: Int
    public var relapseID: UUID
    public var date: Date
    public var lasted: Double

    /// Stores a relapse of its challenge.
    public init(key: String, value: ListedRecord<AbstinenceRelapse>) {
        recordKey = key
        challengeKey = value.owner
        position = value.position
        relapseID = value.element.id
        date = value.element.date
        lasted = value.element.lasted
    }

    /// Writes a changed relapse into the row.
    public func update(to value: ListedRecord<AbstinenceRelapse>) {
        challengeKey = value.owner
        position = value.position
        relapseID = value.element.id
        date = value.element.date
        lasted = value.element.lasted
    }

    /// The relapse with its challenge and place.
    public var value: ListedRecord<AbstinenceRelapse> {
        ListedRecord(owner: challengeKey, position: position, element: AbstinenceRelapse(id: relapseID, date: date, lasted: lasted))
    }
}

/// A reward bought as an exception during an abstinence. Was part of `abstinenceExceptions`.
@Model
public final class StoredAbstinenceException: KeyedRecord {
    @Attribute(.unique) public var recordKey: String
    public var challengeKey: String
    public var position: Int
    public var exceptionID: UUID
    public var date: Date
    public var rewardID: UUID
    public var rewardTitle: String

    /// Stores an exception of its challenge.
    public init(key: String, value: ListedRecord<AbstinenceException>) {
        recordKey = key
        challengeKey = value.owner
        position = value.position
        exceptionID = value.element.id
        date = value.element.date
        rewardID = value.element.rewardID
        rewardTitle = value.element.rewardTitle
    }

    /// Writes a changed exception into the row.
    public func update(to value: ListedRecord<AbstinenceException>) {
        challengeKey = value.owner
        position = value.position
        exceptionID = value.element.id
        date = value.element.date
        rewardID = value.element.rewardID
        rewardTitle = value.element.rewardTitle
    }

    /// The exception with its challenge and place.
    public var value: ListedRecord<AbstinenceException> {
        ListedRecord(
            owner: challengeKey, position: position,
            element: AbstinenceException(id: exceptionID, date: date, rewardID: rewardID, rewardTitle: rewardTitle)
        )
    }
}

/// A shown abstinence milestone notice. Was part of the link kind `abstinenceNotices`.
@Model
public final class StoredAbstinenceNotice: KeyedRecord {
    @Attribute(.unique) public var recordKey: String
    public var listKey: String
    public var position: Int
    public var noticeID: String
    public var challengeID: UUID
    public var title: String
    public var milestone: String
    public var coins: Int
    public var date: Date

    /// Stores a notice.
    public init(key: String, value: ListedRecord<AbstinenceNotice>) {
        recordKey = key
        listKey = value.owner
        position = value.position
        noticeID = value.element.id
        challengeID = value.element.challengeID
        title = value.element.title
        milestone = value.element.milestone
        coins = value.element.coins
        date = value.element.date
    }

    /// Writes a changed notice into the row.
    public func update(to value: ListedRecord<AbstinenceNotice>) {
        listKey = value.owner
        position = value.position
        noticeID = value.element.id
        challengeID = value.element.challengeID
        title = value.element.title
        milestone = value.element.milestone
        coins = value.element.coins
        date = value.element.date
    }

    /// The notice with its place.
    public var value: ListedRecord<AbstinenceNotice> {
        ListedRecord(
            owner: listKey, position: position,
            element: AbstinenceNotice(id: noticeID, challengeID: challengeID, title: title, milestone: milestone, coins: coins, date: date)
        )
    }
}

/// An own challenge category. Was part of the link kind `customCategories`.
@Model
public final class StoredChallengeCategory: KeyedRecord {
    @Attribute(.unique) public var recordKey: String
    public var listKey: String
    public var position: Int
    public var categoryID: UUID
    public var name: String
    public var separate: Bool

    /// Stores a category.
    public init(key: String, value: ListedRecord<CustomChallengeCategory>) {
        recordKey = key
        listKey = value.owner
        position = value.position
        categoryID = value.element.id
        name = value.element.name
        separate = value.element.separate
    }

    /// Writes a changed category into the row.
    public func update(to value: ListedRecord<CustomChallengeCategory>) {
        listKey = value.owner
        position = value.position
        categoryID = value.element.id
        name = value.element.name
        separate = value.element.separate
    }

    /// The category with its place.
    public var value: ListedRecord<CustomChallengeCategory> {
        ListedRecord(owner: listKey, position: position, element: CustomChallengeCategory(id: categoryID, name: name, separate: separate))
    }
}

/// Connects the challenge records with the link table.
@MainActor
public enum ChallengeRecords {
    /// The record types of the challenge area, for the schema.
    public nonisolated static var models: [any PersistentModel.Type] { [
        StoredMilestoneLadder.self, StoredMilestoneStep.self, StoredBadge.self,
        StoredAbstinenceRelapse.self, StoredAbstinenceException.self, StoredAbstinenceNotice.self,
        StoredChallengeCategory.self
    ] }

    /// Routes the moved link kinds to their records.
    public static func bridge() {
        RecordTable.bridge(StoredMilestoneLadder.self)
        RecordTable.bridge(StoredMilestoneStep.self)
        RecordTable.bridge(StoredBadge.self)
        RecordTable.bridgeLists(StoredAbstinenceRelapse.self, kind: .abstinenceRelapses)
        RecordTable.bridgeLists(StoredAbstinenceException.self, kind: .abstinenceExceptions)
        RecordTable.bridgeLists(StoredAbstinenceNotice.self, kind: .abstinenceNotices)
        RecordTable.bridgeLists(StoredChallengeCategory.self, kind: .customCategories)
    }
}
