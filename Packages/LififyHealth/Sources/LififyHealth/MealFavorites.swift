import Foundation
import LififyCore

/// A meal that can be entered again with one tap.
public struct MealTemplate: Codable, Identifiable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var nutrients: [String: Double]
    public var kindRaw: String

    /// Creates a template from its stored parts.
    public init(id: String, title: String, nutrients: [String: Double], kindRaw: String) {
        self.id = id
        self.title = title
        self.nutrients = nutrients
        self.kindRaw = kindRaw
    }

    /// Creates a template from a logged meal. Meals with the same name share one template.
    public init(meal: MealRecord) {
        id = MealFavorites.key(for: meal.title)
        title = meal.title
        nutrients = meal.nutrients
        kindRaw = meal.kindRaw
    }

    /// The calories of the meal, rounded.
    public var calories: Int {
        Int((nutrients[Nutrient.calories.rawValue] ?? 0).rounded())
    }
}

/// Legacy favorite meals. The app no longer shows or edits them; the table stays so that old stores and
/// backups still open and round-trip unchanged (Compatibility rules).
@MainActor
public enum MealFavorites {
    /// The identity of a meal name, ignoring case, accents, and outer spaces.
    public nonisolated static func key(for title: String) -> String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
    }

    /// Returns all favorites by name.
    public static func all() -> [MealTemplate] {
        RecordTable.map(StoredMealFavorite.self).values
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    /// Exports the favorites as JSON for a backup.
    public static func exportJSON() -> String {
        guard let data = try? JSONEncoder().encode(all()) else { return "[]" }
        return String(decoding: data, as: UTF8.self)
    }

    /// Replaces the favorites from a backup.
    public static func restore(json: String) {
        let templates = (try? JSONDecoder().decode([MealTemplate].self, from: Data(json.utf8))) ?? []
        RecordTable.replace(StoredMealFavorite.self, with: Dictionary(templates.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }))
    }

    /// Removes all favorites.
    public static func reset() {
        RecordTable.replace(StoredMealFavorite.self, with: [:])
    }
}
