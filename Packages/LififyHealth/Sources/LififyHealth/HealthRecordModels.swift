import Foundation
import LififyCore
import SwiftData

/// A favorite meal that can be entered again with one tap. Was the link kind `mealFavorites`.
@Model
public final class StoredMealFavorite: LinkCompatibleRecord {
    /// The identity of the meal name, ignoring case, accents, and outer spaces.
    @Attribute(.unique) public var nameKey: String
    public var title: String
    /// The nutrients by `Nutrient` raw value, as JSON. A dictionary column is not portable in SwiftData.
    public var nutrientsData: Data
    public var kindRaw: String

    public static var linkKind: LinkKind { .mealFavorites }
    public var recordKey: String { nameKey }

    /// Stores a favorite under its name key.
    public init(key: String, value: MealTemplate) {
        nameKey = key
        title = value.title
        nutrientsData = Self.encode(value.nutrients)
        kindRaw = value.kindRaw
    }

    /// Writes a changed favorite into the row.
    public func update(to value: MealTemplate) {
        title = value.title
        nutrientsData = Self.encode(value.nutrients)
        kindRaw = value.kindRaw
    }

    /// The favorite as the meal screens use it.
    public var value: MealTemplate {
        let nutrients = (try? JSONDecoder().decode([String: Double].self, from: nutrientsData)) ?? [:]
        return MealTemplate(id: nameKey, title: title, nutrients: nutrients, kindRaw: kindRaw)
    }

    /// Encodes nutrients as JSON.
    private static func encode(_ nutrients: [String: Double]) -> Data {
        (try? JSONEncoder().encode(nutrients)) ?? Data("{}".utf8)
    }
}

/// Connects the health records with the link table.
@MainActor
public enum HealthRecords {
    /// The record types of the health area, for the schema.
    public nonisolated static var models: [any PersistentModel.Type] { [StoredMealFavorite.self] }

    /// Routes the moved link kinds to their records.
    public static func bridge() {
        RecordTable.bridge(StoredMealFavorite.self)
    }
}
