import Foundation

/// What one past day brings to the insights. Missing values stay `nil` and the day is left out
/// of comparisons that need them.
public struct InsightDay: Equatable, Sendable {
    public var dayKey: String
    public var trained: Bool
    /// Counted expenses of the day; `nil` when finance has no bookings that far back.
    public var spentCents: Int?
    public var steps: Int?
    public var fastFood: Bool
    public var mood: Int?
    public var energy: Int?

    /// Creates a day.
    public init(dayKey: String, trained: Bool, spentCents: Int? = nil, steps: Int? = nil, fastFood: Bool = false, mood: Int? = nil, energy: Int? = nil) {
        self.dayKey = dayKey
        self.trained = trained
        self.spentCents = spentCents
        self.steps = steps
        self.fastFood = fastFood
        self.mood = mood
        self.energy = energy
    }
}

/// One found link between two areas, as a short sentence.
public struct Insight: Identifiable, Equatable, Sendable {
    public let id: String
    public let text: String
    /// How many days stood on each side of the comparison.
    public let days: (with: Int, without: Int)

    public static func == (lhs: Insight, rhs: Insight) -> Bool { lhs.id == rhs.id && lhs.text == rhs.text }
}

/// Looks for links between areas over past days and words them as plain observations.
///
/// A link is only shown with at least ``minimumDays`` days on both sides and a gap of at least
/// ``minimumGap`` between the two averages. The sentences describe the person's own data; they
/// make no medical claim and say nothing about cause.
public enum Insights {
    /// Days needed on each side of a comparison.
    public static let minimumDays = 7
    /// The smallest relative gap that is worth a sentence.
    public static let minimumGap = 0.10
    /// The step count that splits active from quiet days.
    public static let quietSteps = 5_000
    /// How many past days the insights look at.
    public static let windowDays = 90

    /// All links found in the days, strongest gap first.
    public static func find(_ days: [InsightDay]) -> [Insight] {
        let sorted = days.sorted { $0.dayKey < $1.dayKey }
        return [spending(sorted), fastFoodAfterQuietDays(sorted), rating(sorted, \.energy, id: "energy"), rating(sorted, \.mood, id: "mood")]
            .compactMap { $0 }
            .sorted { $0.gap > $1.gap }
            .map(\.insight)
    }

    /// Spending on training days against other days.
    static func spending(_ days: [InsightDay]) -> (insight: Insight, gap: Double)? {
        let known = days.filter { $0.spentCents != nil }
        guard let result = compare(known, split: \.trained, value: { Double($0.spentCents ?? 0) }) else { return nil }
        let percent = Int((abs(result.gap) * 100).rounded())
        let text = result.gap < 0
            ? L("An Trainingstagen gibst du \(percent) % weniger aus als an anderen Tagen.", "On training days you spend \(percent) % less than on other days.")
            : L("An Trainingstagen gibst du \(percent) % mehr aus als an anderen Tagen.", "On training days you spend \(percent) % more than on other days.")
        return (Insight(id: "spending", text: text, days: result.days), abs(result.gap))
    }

    /// Fast food on the day after a quiet day against the day after an active one.
    static func fastFoodAfterQuietDays(_ days: [InsightDay]) -> (insight: Insight, gap: Double)? {
        let pairs = zip(days, days.dropFirst()).filter { $0.0.steps != nil && isNextDay($0.0.dayKey, $0.1.dayKey) }
        let quiet = pairs.filter { ($0.0.steps ?? 0) < quietSteps }.map(\.1)
        let active = pairs.filter { ($0.0.steps ?? 0) >= quietSteps }.map(\.1)
        guard quiet.count >= minimumDays, active.count >= minimumDays else { return nil }
        let quietRate = share(quiet, \.fastFood)
        let activeRate = share(active, \.fastFood)
        guard quietRate - activeRate >= minimumGap else { return nil }
        let steps = quietSteps.formatted(.number.locale(Locale(identifier: "de_DE")))
        let text = L(
            "Nach Tagen unter \(steps) Schritten isst du öfter Fast Food: an \(Int((quietRate * 100).rounded())) % statt \(Int((activeRate * 100).rounded())) % der Tage.",
            "After days under \(steps) steps you eat fast food more often: on \(Int((quietRate * 100).rounded())) % instead of \(Int((activeRate * 100).rounded())) % of days."
        )
        return (Insight(id: "fastFood", text: text, days: (quiet.count, active.count)), quietRate - activeRate)
    }

    /// Energy or mood on training days against other days.
    static func rating(_ days: [InsightDay], _ value: KeyPath<InsightDay, Int?>, id: String) -> (insight: Insight, gap: Double)? {
        let rated = days.filter { $0[keyPath: value] != nil }
        guard let result = compare(rated, split: \.trained, value: { Double($0[keyPath: value] ?? 0) }) else { return nil }
        let higher = result.gap > 0
        let text: String
        if id == "energy" {
            text = higher
                ? L("An Trainingstagen bewertest du deine Energie höher.", "On training days you rate your energy higher.")
                : L("An Trainingstagen bewertest du deine Energie niedriger.", "On training days you rate your energy lower.")
        } else {
            text = higher
                ? L("An Trainingstagen bewertest du deine Stimmung besser.", "On training days you rate your mood better.")
                : L("An Trainingstagen bewertest du deine Stimmung schlechter.", "On training days you rate your mood lower.")
        }
        return (Insight(id: id, text: text, days: result.days), abs(result.gap))
    }

    /// The relative gap of an average between days with and without a mark, or `nil` when either
    /// side has too few days, the other side averages zero, or the gap is small.
    static func compare(_ days: [InsightDay], split: KeyPath<InsightDay, Bool>, value: (InsightDay) -> Double) -> (gap: Double, days: (with: Int, without: Int))? {
        let with = days.filter { $0[keyPath: split] }
        let without = days.filter { !$0[keyPath: split] }
        guard with.count >= minimumDays, without.count >= minimumDays else { return nil }
        let base = average(without.map(value))
        guard base > 0 else { return nil }
        let gap = (average(with.map(value)) - base) / base
        return abs(gap) >= minimumGap ? (gap, (with.count, without.count)) : nil
    }

    /// The mean of values, 0 without any.
    private static func average(_ values: [Double]) -> Double {
        values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
    }

    /// The share of days with a mark.
    private static func share(_ days: [InsightDay], _ mark: KeyPath<InsightDay, Bool>) -> Double {
        days.isEmpty ? 0 : Double(days.filter { $0[keyPath: mark] }.count) / Double(days.count)
    }

    /// Whether the second key is the day after the first.
    private static func isNextDay(_ first: String, _ second: String) -> Bool {
        guard let day = Date(dayKey: first), let next = Calendar.current.date(byAdding: .day, value: 1, to: day) else { return false }
        return next.dayKey == second
    }
}
