import Foundation

/// The three kinds the Ultron areas are sorted into on the settings page.
///
/// Every area belongs to exactly one group, so the page can show them in sections and switch a
/// whole group off at once.
enum UltronAreaGroup: CaseIterable {
    case finance, challenges, health

    /// The areas of this group, in the order the page shows them.
    var areas: [UltronAreaName] {
        switch self {
        case .finance:
            [.bookings, .budgets, .fixedCosts, .expectedIncome, .accounts, .portfolio, .shopping, .debts, .sharedExpenses]
        case .challenges:
            [.challenges, .challengeHistory, .coins]
        case .health:
            [.workouts, .meals, .steps, .abstinence, .mood, .body]
        }
    }
}

extension UltronSettings {
    /// Switches every area of the group off. Areas of other groups keep their switch.
    ///
    /// There is deliberately no "all on": a tap must never release more than the person chose.
    static func switchOff(_ group: UltronAreaGroup) {
        enabledAreas.subtract(group.areas)
    }

    /// Whether the person still has to give the code or choose the folder.
    ///
    /// The areas, the writing switch, and the status only make sense once this is false.
    static var needsSetup: Bool { !isConnected }
}
