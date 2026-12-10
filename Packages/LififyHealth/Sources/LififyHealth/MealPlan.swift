import Foundation
import LififyCore
import SwiftData

/// A meal planned for a day, with the ingredients to buy for it.
public struct PlannedMeal: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    /// The day as `yyyy-MM-dd`.
    public var dayKey: String
    public var title: String
    /// One ingredient per entry, such as "200 g Reis".
    public var ingredients: [String]

    /// Creates a planned meal; empty ingredient lines are dropped.
    public init(id: UUID = UUID(), dayKey: String, title: String, ingredients: [String] = []) {
        self.id = id
        self.dayKey = dayKey
        self.title = title
        self.ingredients = ingredients.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
}

/// One stored planned meal, keyed by its ID.
@Model
public final class StoredPlannedMeal: KeyedRecord {
    @Attribute(.unique) public var mealID: String
    public var dayKey: String
    public var title: String
    /// The ingredients as JSON, since a list column is not portable in SwiftData.
    public var ingredientsData: Data

    public var recordKey: String { mealID }

    /// Stores a planned meal.
    public init(key: String, value: PlannedMeal) {
        mealID = key
        dayKey = value.dayKey
        title = value.title
        ingredientsData = (try? JSONEncoder().encode(value.ingredients)) ?? Data("[]".utf8)
    }

    /// Writes a changed meal into the row.
    public func update(to value: PlannedMeal) {
        dayKey = value.dayKey
        title = value.title
        ingredientsData = (try? JSONEncoder().encode(value.ingredients)) ?? Data("[]".utf8)
    }

    /// The planned meal the row stands for.
    public var value: PlannedMeal {
        let ingredients = (try? JSONDecoder().decode([String].self, from: ingredientsData)) ?? []
        return PlannedMeal(id: UUID(uuidString: mealID) ?? UUID(), dayKey: dayKey, title: title, ingredients: ingredients)
    }
}

/// The weekly meal plan and its shopping list.
@MainActor
public enum MealPlanStore {
    /// All planned meals, by day and then title.
    public static func all() -> [PlannedMeal] {
        RecordTable.map(StoredPlannedMeal.self).values.sorted { ($0.dayKey, $0.title) < ($1.dayKey, $1.title) }
    }

    /// The planned meals of the given days.
    public static func meals(on dayKeys: [String]) -> [PlannedMeal] {
        let wanted = Set(dayKeys)
        return all().filter { wanted.contains($0.dayKey) }
    }

    /// Stores a new or changed meal.
    public static func save(_ meal: PlannedMeal) {
        RecordTable.set(StoredPlannedMeal.self, key: meal.id.uuidString, value: meal)
    }

    /// Removes a meal.
    public static func remove(id: UUID) {
        RecordTable.set(StoredPlannedMeal.self, key: id.uuidString, value: nil)
    }

    /// Removes all planned meals.
    public static func reset() {
        RecordTable.replace(StoredPlannedMeal.self, with: [:])
    }

    /// The plan as JSON for a Health or full backup.
    public static func exportJSON() -> String {
        guard let data = try? JSONEncoder().encode(all()) else { return "[]" }
        return String(decoding: data, as: UTF8.self)
    }

    /// Replaces the plan from a backup.
    public static func restore(json: String) {
        let meals = (try? JSONDecoder().decode([PlannedMeal].self, from: Data(json.utf8))) ?? []
        RecordTable.replace(StoredPlannedMeal.self, with: Dictionary(meals.map { ($0.id.uuidString, $0) }, uniquingKeysWith: { first, _ in first }))
    }

    /// The seven day keys of the week that contains a day.
    public static func weekDays(of day: Date, calendar: Calendar = .current) -> [String] {
        guard let start = calendar.dateInterval(of: .weekOfYear, for: day)?.start else { return [day.dayKey] }
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start)?.dayKey }
    }
}

/// Turns planned meals into shopping list entries.
public enum MealPlanShopping {
    /// The ingredients of the meals, each once, ignoring case and outer spaces, in first-seen order.
    /// An ingredient used by several meals shows how often, such as "Milch (2×)".
    public static func ingredients(of meals: [PlannedMeal]) -> [String] {
        var order: [String] = []
        var names: [String: String] = [:]
        var counts: [String: Int] = [:]
        for ingredient in meals.flatMap(\.ingredients) {
            let key = ingredient.lowercased()
            if names[key] == nil {
                names[key] = ingredient
                order.append(key)
            }
            counts[key, default: 0] += 1
        }
        return order.map { key in
            let name = names[key] ?? key
            return (counts[key] ?? 1) > 1 ? "\(name) (\(counts[key] ?? 1)×)" : name
        }
    }

    /// Adds the ingredients to the shopping list, skipping those still open on it.
    ///
    /// - Parameters:
    ///   - meals: The planned meals.
    ///   - group: The shopping group the entries go into.
    ///   - context: The database context.
    /// - Returns: How many entries were added.
    @MainActor
    @discardableResult
    public static func addToShoppingList(_ meals: [PlannedMeal], group: String, context: ModelContext) -> Int {
        let open = ((try? context.fetch(FetchDescriptor<ShoppingItem>())) ?? [])
            .filter { !$0.isPurchased }
            .map { $0.name.lowercased() }
        var added = 0
        for name in ingredients(of: meals) where !open.contains(name.lowercased()) {
            context.insert(ShoppingItem(name: name, groupName: group))
            added += 1
        }
        try? context.save()
        return added
    }
}
