import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import Foundation
import SwiftData

/// One finished one-time move of stored data. It is saved together with the moved rows.
@Model
final class DataMigrationRecord {
    @Attribute(.unique) var area: String
    var completedAt: Date

    init(area: String, completedAt: Date = .now) {
        self.area = area
        self.completedAt = completedAt
    }
}

/// The first stored schema, with finance only.
enum LififySchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] {
        [
            Account.self,
            LedgerEntry.self,
            TransactionSplit.self,
            FixedCost.self,
            VariableBudget.self,
            BudgetPool.self,
            IncomeForecast.self,
            ShoppingItem.self,
            DebtEntry.self,
            ExpenseGroup.self,
            ExpenseGroupLine.self,
            PortfolioHolding.self,
            SavedArticle.self
        ]
    }
}

/// Adds challenges, coins, and rewards.
enum LififySchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] {
        LififySchemaV1.models + [
            ChallengeCalendarEvent.self,
            LififySchemaV3.ChallengeItem.self,
            ChallengeCompletion.self,
            ChallengeGroup.self,
            CoinTransaction.self,
            RewardItem.self,
            RewardPurchase.self,
            BucketListItem.self
        ]
    }
}

/// Moves side data from UserDefaults into the database.
enum LififySchemaV3: VersionedSchema {
    static let versionIdentifier = Schema.Version(3, 0, 0)
    static var models: [any PersistentModel.Type] {
        LififySchemaV2.models + [
            DataMigrationRecord.self,
            StoredHoldingLot.self,
            StoredSavingsPlan.self,
            StoredClosedPosition.self,
            StoredHoldingMarket.self,
            StoredPortfolioLink.self,
            StoredLink.self,
            StoredTransferForecast.self,
            StoredNoticeTemplate.self,
            StoredStreakState.self,
            StoredWorkoutLink.self,
            StoredMeal.self
        ]
    }

    /// The meal as stored up to 0.7.1, frozen so those stores can still be opened.
    /// Versions 3 to 10 share it. Version 11 adds `yummaiID`.
    @Model
    final class StoredMeal {
        @Attribute(.unique) var mealID: UUID
        var dayKey: String
        var title: String
        var note: String
        var correction: String
        var createdAt: Date
        var sourceRaw: String
        var statusRaw: String
        var photoName: String?
        var nutrientsData: Data
        var kindRaw: String
        var chargeID: UUID?

        /// Creates a stored meal with the columns of 0.7.1.
        init(mealID: UUID = UUID(), dayKey: String, title: String, sourceRaw: String = "manual") {
            self.mealID = mealID
            self.dayKey = dayKey
            self.title = title
            note = ""
            correction = ""
            createdAt = .now
            self.sourceRaw = sourceRaw
            statusRaw = "confirmed"
            nutrientsData = Data("{}".utf8)
            kindRaw = "balanced"
        }
    }

    /// The challenge as stored up to 0.5.5, frozen so those stores can still be opened.
    /// Versions 2 and 3 share it. `groupID` is the column that version 4 removes.
    @Model
    final class ChallengeItem {
        @Attribute(.unique) var id: UUID
        var title: String
        var details: String
        var categoryRaw: String
        var recurrenceRaw: String
        var startDate: Date?
        var endDate: Date?
        var weeklyDays: String
        var rewardCoins: Int
        var streakTarget: Int
        var groupID: UUID?
        var groupIDsRaw: String = ""
        var isArchived: Bool
        var externalIdentifier: String?
        var isReadOnly: Bool
        var createdAt: Date

        /// Creates a stored challenge with the defaults of 0.5.5.
        init(id: UUID = UUID(), title: String, groupID: UUID? = nil, createdAt: Date = .now) {
            self.id = id
            self.title = title
            details = ""
            categoryRaw = ChallengeCategory.other.rawValue
            recurrenceRaw = ChallengeRecurrence.none.rawValue
            weeklyDays = ""
            rewardCoins = 10
            streakTarget = 0
            self.groupID = groupID
            groupIDsRaw = groupID?.uuidString ?? ""
            isArchived = false
            isReadOnly = false
            self.createdAt = createdAt
        }
    }
}

/// Version 4 removes the single-group column. `groupIDsRaw` holds all memberships.
enum LififySchemaV4: VersionedSchema {
    static let versionIdentifier = Schema.Version(4, 0, 0)
    static var models: [any PersistentModel.Type] {
        let frozen = ObjectIdentifier(LififySchemaV3.ChallengeItem.self)
        return LififySchemaV3.models.filter { ObjectIdentifier($0) != frozen } + [ChallengeItem.self]
    }

    /// The challenge as stored from 0.6.0 to 0.7.0, frozen so those stores can still be opened.
    /// Versions 4 to 9 share it. Version 10 adds `priorityRaw`.
    @Model
    final class ChallengeItem {
        @Attribute(.unique) var id: UUID
        var title: String
        var details: String
        var categoryRaw: String
        var recurrenceRaw: String
        var startDate: Date?
        var endDate: Date?
        var weeklyDays: String
        var rewardCoins: Int
        var streakTarget: Int
        var groupIDsRaw: String = ""
        var isArchived: Bool
        var externalIdentifier: String?
        var isReadOnly: Bool
        var createdAt: Date

        /// Creates a stored challenge with the defaults of 0.7.0.
        init(id: UUID = UUID(), title: String, createdAt: Date = .now) {
            self.id = id
            self.title = title
            details = ""
            categoryRaw = ChallengeCategory.other.rawValue
            recurrenceRaw = ChallengeRecurrence.none.rawValue
            weeklyDays = ""
            rewardCoins = 10
            streakTarget = 0
            isArchived = false
            isReadOnly = false
            self.createdAt = createdAt
        }
    }
}

/// Version 5 gives records with their own life a model instead of a JSON link row: milestone
/// ladders and reached steps, walking badges, rebalancing targets, knock-out terms, meal
/// favorites, abstinence relapses, exceptions, and notices, and own challenge categories.
/// The stage only adds tables; `RecordLinkMigration` moves the link rows once at launch.
enum LififySchemaV5: VersionedSchema {
    static let versionIdentifier = Schema.Version(5, 0, 0)
    static var models: [any PersistentModel.Type] {
        LififySchemaV4.models + ChallengeRecords.models + FinanceRecords.models + HealthRecords.models
    }
}

/// Version 6 adds the contract terms of fixed costs (`StoredContractTerms`). The stage only adds
/// a table; no existing model changes, so version 5 stays as it is.
enum LififySchemaV6: VersionedSchema {
    static let versionIdentifier = Schema.Version(6, 0, 0)
    static var models: [any PersistentModel.Type] {
        LififySchemaV5.models + [StoredContractTerms.self]
    }
}

/// Version 7 adds the pauses of the streaks (`StoredChallengePause`). The stage only adds a table.
enum LififySchemaV7: VersionedSchema {
    static let versionIdentifier = Schema.Version(7, 0, 0)
    static var models: [any PersistentModel.Type] {
        LififySchemaV6.models + [StoredChallengePause.self]
    }
}

/// Version 8 adds the weekly meal plan (`StoredPlannedMeal`). The stage only adds a table.
enum LififySchemaV8: VersionedSchema {
    static let versionIdentifier = Schema.Version(8, 0, 0)
    static var models: [any PersistentModel.Type] {
        LififySchemaV7.models + [StoredPlannedMeal.self]
    }
}

/// Version 9 adds the day ratings of the evening wrap-up (`StoredDayRating`). The stage only adds a table.
enum LififySchemaV9: VersionedSchema {
    static let versionIdentifier = Schema.Version(9, 0, 0)
    static var models: [any PersistentModel.Type] {
        LififySchemaV8.models + [StoredDayRating.self]
    }
}

/// Version 10 adds the priority of a challenge (`ChallengeItem.priorityRaw`, default medium).
/// The stage is lightweight: the new column takes its default in every existing row.
enum LififySchemaV10: VersionedSchema {
    static let versionIdentifier = Schema.Version(10, 0, 0)
    static var models: [any PersistentModel.Type] {
        let frozen = ObjectIdentifier(LififySchemaV4.ChallengeItem.self)
        return LififySchemaV9.models.filter { ObjectIdentifier($0) != frozen } + [LififyCore.ChallengeItem.self]
    }
}

/// Version 11 adds the optional Yummai id of a meal (`StoredMeal.yummaiID`, empty for every old meal).
/// The stage is lightweight: the new column is empty in every existing row.
enum LififySchemaV11: VersionedSchema {
    static let versionIdentifier = Schema.Version(11, 0, 0)
    static var models: [any PersistentModel.Type] {
        let frozen = ObjectIdentifier(LififySchemaV3.StoredMeal.self)
        return LififySchemaV10.models.filter { ObjectIdentifier($0) != frozen } + [LififyHealth.StoredMeal.self]
    }
}

/// The schema the app opens. Tests use it too.
typealias LififySchemaCurrent = LififySchemaV11

/// The upgrade path between all stored schema versions.
enum LififyMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [LififySchemaV1.self, LififySchemaV2.self, LififySchemaV3.self, LififySchemaV4.self, LififySchemaV5.self, LififySchemaV6.self, LififySchemaV7.self, LififySchemaV8.self, LififySchemaV9.self, LififySchemaV10.self, LififySchemaV11.self]
    }

    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: LififySchemaV1.self, toVersion: LififySchemaV2.self),
            .lightweight(fromVersion: LififySchemaV2.self, toVersion: LififySchemaV3.self),
            .custom(
                fromVersion: LififySchemaV3.self,
                toVersion: LififySchemaV4.self,
                willMigrate: { try keepSingleGroups(in: $0) },
                didMigrate: nil
            ),
            .lightweight(fromVersion: LififySchemaV4.self, toVersion: LififySchemaV5.self),
            .lightweight(fromVersion: LififySchemaV5.self, toVersion: LififySchemaV6.self),
            .lightweight(fromVersion: LififySchemaV6.self, toVersion: LififySchemaV7.self),
            .lightweight(fromVersion: LififySchemaV7.self, toVersion: LififySchemaV8.self),
            .lightweight(fromVersion: LififySchemaV8.self, toVersion: LififySchemaV9.self),
            .lightweight(fromVersion: LififySchemaV9.self, toVersion: LififySchemaV10.self),
            .lightweight(fromVersion: LififySchemaV10.self, toVersion: LififySchemaV11.self)
        ]
    }

    /// Copies a group that exists only in the old column, before that column is dropped.
    private static func keepSingleGroups(in context: ModelContext) throws {
        for challenge in try context.fetch(FetchDescriptor<LififySchemaV3.ChallengeItem>())
        where challenge.groupIDsRaw.isEmpty {
            if let group = challenge.groupID { challenge.groupIDsRaw = group.uuidString }
        }
        try context.save()
    }
}
