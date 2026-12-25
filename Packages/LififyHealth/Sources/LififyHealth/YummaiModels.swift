import Foundation

/// The answer of the Yummai nutrition API. Only what Lifify reads is listed.
public struct YummaiResponse: Codable, Equatable, Sendable {
    public var from: String
    public var to: String
    public var entries: [YummaiEntry]
    /// True when the period holds more than 3000 meals. The answer is then incomplete.
    public var truncated: Bool

    public init(from: String, to: String, entries: [YummaiEntry], truncated: Bool = false) {
        self.from = from
        self.to = to
        self.entries = entries
        self.truncated = truncated
    }
}

/// One meal of the Yummai diary.
public struct YummaiEntry: Codable, Equatable, Sendable {
    /// Stays the same as long as the meal exists. The sync matches by it.
    public var id: String
    public var title: String
    /// `createdAt` is the phone's local time without a zone, such as `2026-12-15T08:10:00.000`.
    public var createdAt: String
    /// The day of `createdAt`, as `JJJJ-MM-TT`.
    public var date: String
    public var nutrients: [String: Double]

    public init(id: String, title: String, createdAt: String, date: String, nutrients: [String: Double] = [:]) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.date = date
        self.nutrients = nutrients
    }
}

/// Turns a Yummai meal into a Lifify meal.
public enum YummaiMapping {
    /// The Yummai nutrient names that Lifify keeps, and the Lifify nutrient each one feeds.
    /// Sugar, salt, and cholesterol have no place in Lifify and are left out.
    static let nutrientNames: [String: Nutrient] = [
        "caloriesKcal": .calories, "proteinG": .protein, "carbsG": .carbohydrate, "fatG": .fat,
        "saturatedFatG": .saturatedFat, "omega3G": .omega3, "omega6G": .omega6, "fiberG": .fiber,
        "vitaminDUg": .vitaminD, "vitaminB12Ug": .vitaminB12, "vitaminCMg": .vitaminC,
        "calciumMg": .calcium, "ironMg": .iron, "magnesiumMg": .magnesium
    ]

    /// Builds the Lifify meal. `existing` keeps its local id, kind, and charge, so a second call changes nothing.
    public static func meal(from entry: YummaiEntry, existing: MealRecord? = nil, calendar: Calendar = .current) -> MealRecord {
        var record = existing ?? MealRecord(dayKey: entry.date, title: entry.title, source: .yummai, status: .confirmed)
        record.dayKey = entry.date
        record.title = entry.title
        record.createdAt = createdAt(entry, calendar: calendar)
        record.source = .yummai
        record.status = .confirmed
        record.yummaiID = entry.id
        record.nutrients = nutrients(entry.nutrients)
        return record
    }

    /// Maps the nutrient names. A nutrient with 0 is "not recorded or really zero", so it is left out.
    static func nutrients(_ values: [String: Double]) -> [String: Double] {
        var result: [String: Double] = [:]
        for (name, nutrient) in nutrientNames {
            if let value = values[name], value != 0 { result[nutrient.rawValue] = value }
        }
        return result
    }

    /// Reads the local time. Without a readable time the meal sits at noon of its day.
    static func createdAt(_ entry: YummaiEntry, calendar: Calendar) -> Date {
        for format in ["yyyy-MM-dd'T'HH:mm:ss.SSS", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm"] {
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = format
            if let date = formatter.date(from: entry.createdAt) { return date }
        }
        let day = NutritionPlan.date(from: entry.date, calendar: calendar) ?? .now
        return calendar.date(byAdding: .hour, value: 12, to: day) ?? day
    }
}
