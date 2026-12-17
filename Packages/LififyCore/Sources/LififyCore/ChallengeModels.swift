import Foundation
import SwiftData

/// The range the challenge calendar shows.
public enum ChallengeCalendarViewMode: String, CaseIterable, Identifiable {
    case day
    case week
    case month

    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .day: Strings.General.day
        case .week: Strings.General.week
        case .month: Strings.General.month
        }
    }
}

/// How often a challenge repeats.
public enum ChallengeRecurrence: String, Codable, CaseIterable, Identifiable, Sendable {
    case none
    case irregular
    case daily
    case weekly
    case monthly
    case yearly

    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .none: Strings.General.once
        case .irregular: Strings.General.irregular
        case .daily: Strings.General.daily
        case .weekly: Strings.General.weekly
        case .monthly: Strings.General.monthly
        case .yearly: Strings.General.yearly
        }
    }
}
/// The kind of challenge, which decides how it is checked off.
public enum ChallengeCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case health
    case abstinence
    case habit
    case sport
    case todo
    case other

    public var id: String { rawValue }

    /// The categories offered when creating a challenge. More can be added in settings.
    public static let offered: [ChallengeCategory] = [.sport, .abstinence, .other]

    public var label: String {
        switch self {
        case .health: Strings.General.health
        case .abstinence: Strings.General.abstinence
        case .habit: Strings.General.habit
        case .sport: Strings.General.sport
        case .todo: Strings.General.toDo
        case .other: Strings.General.other
        }
    }
}
/// A calendar event, imported or created in Lifify, that serves as a time slot.
@Model
public final class ChallengeCalendarEvent {
    @Attribute(.unique) public var id: UUID
    public var title: String
    public var details: String
    public var startDate: Date
    public var endDate: Date
    public var isAllDay: Bool
    public var colorHex: String
    public var icon: String
    public var linkedChallengeID: UUID?
    public var linkedChallengeGroupID: UUID?
    public var linkedRewardID: UUID?
    public var externalIdentifier: String?
    public var isReadOnly: Bool

    public init(
        id: UUID = UUID(),
        title: String,
        details: String = "",
        startDate: Date,
        endDate: Date,
        isAllDay: Bool = false,
        colorHex: String = "#4F7CAC",
        icon: String = "calendar",
        linkedChallengeID: UUID? = nil,
        linkedChallengeGroupID: UUID? = nil,
        linkedRewardID: UUID? = nil,
        externalIdentifier: String? = nil,
        isReadOnly: Bool = false
    ) {
        self.id = id
        self.title = title
        self.details = details
        self.startDate = startDate
        self.endDate = endDate
        self.isAllDay = isAllDay
        self.colorHex = colorHex
        self.icon = icon
        self.linkedChallengeID = linkedChallengeID
        self.linkedChallengeGroupID = linkedChallengeGroupID
        self.linkedRewardID = linkedRewardID
        self.externalIdentifier = externalIdentifier
        self.isReadOnly = isReadOnly
    }
}

/// Texts for challenge suggestions from reminders.
public enum RecommendationCopy {
    public static var empty: String { Strings.General.noImportedRecommendations }
    public static var heading: String { Strings.General.recommendations }
}

/// Recognizes an event that only suggests a reminder as a challenge.
extension ChallengeCalendarEvent {
    public var isReminderSuggestion: Bool {
        externalIdentifier?.hasPrefix("reminder:") == true
    }
}

/// How important a challenge is. It orders the challenges within each section of the board.
public enum ChallengePriority: String, CaseIterable, Identifiable, Sendable {
    case low
    case medium
    case high

    public var id: String { rawValue }

    /// The order on the board: a higher rank stands further up.
    public var rank: Int {
        switch self {
        case .low: 0
        case .medium: 1
        case .high: 2
        }
    }

    /// The name shown in the form.
    public var label: String {
        switch self {
        case .low: Strings.Challenges.priorityLow
        case .medium: Strings.Challenges.priorityMedium
        case .high: Strings.Challenges.priorityHigh
        }
    }
}

/// A challenge with schedule, reward, and group membership.
@Model
public final class ChallengeItem {
    @Attribute(.unique) public var id: UUID
    public var title: String
    public var details: String
    public var categoryRaw: String
    public var recurrenceRaw: String
    public var startDate: Date?
    public var endDate: Date?
    public var weeklyDays: String
    public var rewardCoins: Int
    public var streakTarget: Int
    /// The one source for group membership, including the group from its event. Write through `groupIDs`.
    public var groupIDsRaw: String = ""
    public var isArchived: Bool
    public var externalIdentifier: String?
    public var isReadOnly: Bool
    public var createdAt: Date
    /// The stored priority (`ChallengePriority` raw value). Stores and backups from before 0.7.1 fill medium.
    public var priorityRaw: String = "medium"

    public var category: ChallengeCategory {
        get { ChallengeCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }
    /// The priority that orders the challenge within its section; an unknown value reads as medium.
    public var priority: ChallengePriority {
        get { ChallengePriority(rawValue: priorityRaw) ?? .medium }
        set { priorityRaw = newValue.rawValue }
    }
    public var recurrence: ChallengeRecurrence {
        get { ChallengeRecurrence(rawValue: recurrenceRaw) ?? .none }
        set { recurrenceRaw = newValue.rawValue }
    }
    public var weekdaySet: Set<Int> {
        get { Set(weeklyDays.split(separator: ",").compactMap { Int($0) }) }
        set { weeklyDays = newValue.sorted().map(String.init).joined(separator: ",") }
    }

    public var groupIDs: [UUID] {
        get { ChallengeGroups.ids(primary: nil, stored: groupIDsRaw) }
        set { groupIDsRaw = ChallengeGroups.stored(newValue) }
    }

    /// Says whether the challenge belongs to the group.
    public func belongs(to group: UUID) -> Bool {
        ChallengeGroups.contains(groupIDs, group)
    }

    public init(
        id: UUID = UUID(),
        title: String,
        details: String = "",
        category: ChallengeCategory = .other,
        recurrence: ChallengeRecurrence = .none,
        startDate: Date? = .now,
        endDate: Date? = nil,
        weeklyDays: Set<Int> = [],
        rewardCoins: Int = 10,
        streakTarget: Int = 0,
        groupID: UUID? = nil,
        isArchived: Bool = false,
        externalIdentifier: String? = nil,
        isReadOnly: Bool = false,
        createdAt: Date = .now,
        priority: ChallengePriority = .medium
    ) {
        self.id = id
        self.title = title
        self.details = details
        self.categoryRaw = category.rawValue
        self.recurrenceRaw = recurrence.rawValue
        self.startDate = startDate
        self.endDate = endDate
        self.weeklyDays = weeklyDays.sorted().map(String.init).joined(separator: ",")
        self.rewardCoins = rewardCoins
        self.streakTarget = streakTarget
        self.groupIDsRaw = groupID?.uuidString ?? ""
        self.isArchived = isArchived
        self.externalIdentifier = externalIdentifier
        self.isReadOnly = isReadOnly
        self.createdAt = createdAt
        self.priorityRaw = priority.rawValue
    }
}
/// One day a challenge was done, with the coins it earned.
@Model
public final class ChallengeCompletion {
    @Attribute(.unique) public var id: UUID
    public var challengeID: UUID
    public var date: Date
    public var earnedCoins: Int

    public init(id: UUID = UUID(), challengeID: UUID, date: Date, earnedCoins: Int) {
        self.id = id
        self.challengeID = challengeID
        self.date = date
        self.earnedCoins = earnedCoins
    }
}
/// A named group of challenges.
@Model
public final class ChallengeGroup {
    @Attribute(.unique) public var id: UUID
    public var title: String
    public var details: String
    public var startDate: Date?
    public var colorHex: String

    public init(id: UUID = UUID(), title: String, details: String = "", startDate: Date? = nil, colorHex: String = "#7B61A8") {
        self.id = id
        self.title = title
        self.details = details
        self.startDate = startDate
        self.colorHex = colorHex
    }
}

/// One booking in the coin wallet. Spending is negative.
@Model
public final class CoinTransaction {
    @Attribute(.unique) public var id: UUID
    public var date: Date
    public var title: String
    public var amount: Int
    public var referenceID: UUID?

    public init(id: UUID = UUID(), date: Date = .now, title: String, amount: Int, referenceID: UUID? = nil) {
        self.id = id
        self.date = date
        self.title = title
        self.amount = amount
        self.referenceID = referenceID
    }
}

/// A reward that can be bought in the shop.
@Model
public final class RewardItem {
    @Attribute(.unique) public var id: UUID
    public var title: String
    public var details: String
    public var price: Int
    public var icon: String
    public var colorHex: String
    public var urlString: String
    public var bucketListItemID: UUID?
    public var isActive: Bool

    public init(
        id: UUID = UUID(),
        title: String,
        details: String = "",
        price: Int,
        icon: String = "gift",
        colorHex: String = "#C78335",
        urlString: String = "",
        bucketListItemID: UUID? = nil,
        isActive: Bool = true
    ) {
        self.id = id
        self.title = title
        self.details = details
        self.price = price
        self.icon = icon
        self.colorHex = colorHex
        self.urlString = urlString
        self.bucketListItemID = bucketListItemID
        self.isActive = isActive
    }
}

/// One bought reward.
@Model
public final class RewardPurchase {
    @Attribute(.unique) public var id: UUID
    public var rewardID: UUID
    public var title: String
    public var price: Int
    public var date: Date

    public init(id: UUID = UUID(), rewardID: UUID, title: String, price: Int, date: Date = .now) {
        self.id = id
        self.rewardID = rewardID
        self.title = title
        self.price = price
        self.date = date
    }
}

/// A bucket list entry. The feature is hidden, and stored data stays readable.
@Model
public final class BucketListItem {
    @Attribute(.unique) public var id: UUID
    public var title: String
    public var details: String
    public var targetYear: Int
    public var isCompleted: Bool
    public var linkedRewardID: UUID?

    public init(
        id: UUID = UUID(),
        title: String,
        details: String = "",
        targetYear: Int = Calendar.current.component(.year, from: .now),
        isCompleted: Bool = false,
        linkedRewardID: UUID? = nil
    ) {
        self.id = id
        self.title = title
        self.details = details
        self.targetYear = targetYear
        self.isCompleted = isCompleted
        self.linkedRewardID = linkedRewardID
    }
}
// End of challenge models.
