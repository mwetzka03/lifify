import Foundation
import LififyCore
import LififyFinance
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The emergency fund in months of fixed and variable costs, with its traffic light.
    @Suite("Emergency fund coverage")
    @MainActor
    struct EmergencyCoverageTests {
        private let now = date(2026, 6, 15)

        @Test func monthlyCostsAreFixedCostsPerYearOverTwelvePlusVariableBudgets() async throws {
            try await withTestStore { _ in
                let costs = [
                    FixedCost(name: "Miete", amountCents: 80_000),
                    FixedCost(name: "Versicherung", amountCents: 12_000, cadence: .yearly),
                    FixedCost(name: "Sparplan: Welt", amountCents: 50_000)
                ]
                let budgets = [VariableBudget(name: "Essen", monthlyAmountCents: 40_000), VariableBudget(name: "Freizeit", monthlyAmountCents: 10_000)]
                #expect(EmergencyCoverage.monthlyCosts(costs: costs, budgets: budgets, now: now) == 131_000)
            }
        }

        @Test func monthsAndLightFollowTheMarks() {
            let months = EmergencyCoverage.months(fundCents: 450_000, monthlyCostCents: 100_000)
            #expect(months == 4.5)
            #expect(EmergencyCoverage.months(fundCents: 450_000, monthlyCostCents: 0) == nil)
            #expect(EmergencyCoverage.months(fundCents: -5_000, monthlyCostCents: 100_000) == 0)
            #expect(EmergencyCoverage.light(months: 2.9, yellow: 3, green: 6) == .red)
            #expect(EmergencyCoverage.light(months: 3, yellow: 3, green: 6) == .yellow)
            #expect(EmergencyCoverage.light(months: 6, yellow: 3, green: 6) == .yellow)
            #expect(EmergencyCoverage.light(months: 6.1, yellow: 3, green: 6) == .green)
        }

        @Test func marksComeFromTheSettingsAndStayInOrder() async throws {
            try await withTestStore { store in
                #expect(EmergencyCoverage.thresholds() == (3, 6))
                store.defaults.set(4, forKey: EmergencyCoverage.yellowKey)
                store.defaults.set(2, forKey: EmergencyCoverage.greenKey)
                #expect(EmergencyCoverage.thresholds() == (4, 4))
            }
        }

        @Test func milestoneValuesCarryTheMonthlyCosts() async throws {
            try await withTestStore { store in
                store.context.insert(FixedCost(name: "Miete", amountCents: 80_000))
                store.context.insert(VariableBudget(name: "Essen", monthlyAmountCents: 20_000))
                try store.context.save()
                #expect(ProgressionService.values(context: store.context, sessions: [], now: now).monthlyCostCents == 100_000)
            }
        }
    }
}
