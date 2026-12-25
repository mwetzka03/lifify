import Foundation
import LififyChallenges
import LififyCore
import LififyFinance
import LififyHealth
import SwiftData

/// The areas Ultron may be given, as the file names them.
enum UltronAreaName: String, CaseIterable {
    case bookings, budgets, fixedCosts = "fixed_costs", expectedIncome = "expected_income", accounts, portfolio
    case shopping, debts, sharedExpenses = "shared_expenses", challenges, challengeHistory = "challenge_history"
    case coins, workouts, meals, steps, abstinence, mood, body
}

/// What the person allowed, and the values that do not come from the database.
struct UltronBuildInput {
    /// The areas whose switch is on. Every other area is missing from the file.
    var enabled: Set<UltronAreaName>
    /// Whether Ultron may enter things. Without it `actions` stays empty.
    var allowsWriting: Bool
    var workouts: [WorkoutSession] = []
    /// Steps per day, newest data from Apple Health.
    var steps: [HealthDayValue] = []
    var done: [UltronDone] = []
    /// Real time in seconds since 1970 (not the developer day).
    var written: Int = Int(Date().timeIntervalSince1970)
    var now: Date = FinanceClock.now
    var defaults: UserDefaults = AppDefaults.store
}

/// Builds `Lifify.box` from the database.
///
/// Texts and names are cleaned here, so the file never holds notes, IBANs, or the names of people.
@MainActor
struct UltronStateBuilder {
    let context: ModelContext
    let input: UltronBuildInput
    let calendar = Calendar.current

    /// Reads everything once. The rows come from these arrays.
    let entries: [LedgerEntry]
    let accounts: [Account]
    let splits: [TransactionSplit]
    let holdings: [PortfolioHolding]
    let budgets: [VariableBudget]
    let challenges: [ChallengeItem]
    let completions: [ChallengeCompletion]
    /// Names of people from debts and shared expenses; they never appear in clear text.
    let people: [String]

    /// Reads the database and prepares the builder.
    init(context: ModelContext, input: UltronBuildInput) {
        self.context = context
        self.input = input
        func all<T: PersistentModel>(_ type: T.Type) -> [T] { (try? context.fetch(FetchDescriptor<T>())) ?? [] }
        entries = all(LedgerEntry.self)
        accounts = all(Account.self)
        splits = all(TransactionSplit.self)
        holdings = all(PortfolioHolding.self)
        budgets = all(VariableBudget.self).sorted { $0.name < $1.name }
        challenges = all(ChallengeItem.self)
        completions = all(ChallengeCompletion.self)
        people = all(DebtEntry.self).map(\.contactName) + all(ExpenseGroupLine.self).map(\.name)
    }

    /// The state with the areas that are switched on.
    func build() -> UltronState {
        var areas: [String: UltronArea] = [:]
        for name in UltronAreaName.allCases where input.enabled.contains(name) {
            if let area = area(name) { areas[name.rawValue] = area }
        }
        return UltronState(
            written: input.written,
            overview: overview(),
            areas: areas,
            actions: input.allowsWriting ? actions() : [:],
            done: Array(input.done.suffix(50))
        )
    }

    /// One area, or nil when it has nothing to say.
    private func area(_ name: UltronAreaName) -> UltronArea? {
        switch name {
        case .bookings: bookingsArea()
        case .budgets: budgetsArea()
        case .fixedCosts: fixedCostsArea()
        case .expectedIncome: expectedIncomeArea()
        case .accounts: accountsArea()
        case .portfolio: portfolioArea()
        case .shopping: shoppingArea()
        case .debts: debtsArea()
        case .sharedExpenses: sharedExpensesArea()
        case .challenges: challengesArea()
        case .challengeHistory: challengeHistoryArea()
        case .coins: coinsArea()
        case .workouts: workoutsArea()
        case .meals: mealsArea()
        case .steps: stepsArea()
        case .abstinence: abstinenceArea()
        case .mood: moodArea()
        case .body: bodyArea()
        }
    }

    // MARK: - Overview

    /// The figures Ultron sees at the first question. Only values from areas that are switched on, never balances.
    private func overview() -> [String: JSONValue] {
        var values: [String: JSONValue] = ["app_version": .string(AppVersion.current)]
        if input.enabled.contains(.budgets) {
            let budget = HomeBudget.current(context: context, now: input.now)
            values["budget_left"] = Self.euro(budget.remaining)
            if let daily = budget.dailyAllowance(now: input.now) { values["budget_per_day"] = Self.euro(daily) }
            if let until = budget.nextSalary { values["budget_until"] = .string(Self.day(until)) }
        }
        if input.enabled.contains(.challenges) {
            values["open_challenges_today"] = .number(Double(openChallengesToday()))
        }
        if input.enabled.contains(.steps), let today = steps(on: input.now) { values["steps_today"] = .number(Double(today)) }
        if input.enabled.contains(.meals) { addCalories(to: &values) }
        return values
    }

    /// Calories eaten today and the day's goal, when the body data is complete.
    private func addCalories(to values: inout [String: JSONValue]) {
        let key = NutritionPlan.dayKey(input.now, calendar: calendar)
        let confirmed = NutritionPlan.onDay(key, meals: MealLog.all()).filter { $0.status == .confirmed }
        values["calories_today"] = .number(Double(NutritionPlan.rounded(.calories, meals: confirmed)))
        let trained = NutritionPlan.trained(on: input.now, sessions: input.workouts, calendar: calendar)
        if let goal = NutritionPlan.dayTarget(measures: UserBody.current(defaults: input.defaults), birth: UserProfile.birth(defaults: input.defaults), on: input.now, trained: trained, calendar: calendar) {
            values["calories_goal"] = .number(Double(goal))
        }
    }

    /// The challenges that are due today and not yet done.
    private func openChallengesToday() -> Int {
        challenges.filter { !$0.isArchived && ChallengeService.isDue($0, on: input.now) && !ChallengeService.isCompleted($0, on: input.now, completions: completions) }.count
    }

    /// Steps of one day from the given values.
    func steps(on day: Date) -> Int? {
        input.steps.first { calendar.isDate($0.date, inSameDayAs: day) }.map { Int($0.value.rounded()) }
    }

    // MARK: - Formats

    /// Euros as a number: cents are divided as a `Decimal`, never as a `Double`. The `Decimal` is read
    /// through its text, so 1999999 cents give exactly 19999.99 and not 19999.989999999998.
    static func euro(_ cents: Int) -> JSONValue {
        let euros = NSDecimalNumber(decimal: Decimal(cents) / 100)
        return .number(Double(euros.stringValue) ?? euros.doubleValue)
    }

    /// A day as `JJJJ-MM-TT` in local time.
    static func day(_ date: Date, calendar: Calendar = .current) -> String {
        NutritionPlan.dayKey(date, calendar: calendar)
    }

    /// A row without its empty values.
    static func row(_ pairs: KeyValuePairs<String, JSONValue?>) -> [String: JSONValue] {
        var result: [String: JSONValue] = [:]
        for (key, value) in pairs {
            guard let value else { continue }
            if case .string(let text) = value, text.isEmpty { continue }
            if case .null = value { continue }
            result[key] = value
        }
        return result
    }

    /// Names that stay unique: the second "Sparen" becomes "Sparen (2)".
    static func uniqueNames(_ items: [(id: UUID, name: String)]) -> [UUID: String] {
        var seen: [String: Int] = [:]
        var result: [UUID: String] = [:]
        for item in items {
            let count = (seen[item.name] ?? 0) + 1
            seen[item.name] = count
            result[item.id] = count == 1 ? item.name : "\(item.name) (\(count))"
        }
        return result
    }

    /// A text for the file without IBAN and names.
    func clean(_ text: String) -> String {
        UltronRedaction.clean(text, names: people, defaults: input.defaults)
    }

    /// The title of a challenge. An abstinence title only appears in its own area.
    func challengeTitle(_ challenge: ChallengeItem) -> String {
        challenge.category == .abstinence ? Strings.General.ultronAbstinenceTitle : clean(challenge.title)
    }
}
