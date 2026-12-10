import Foundation
import LififyCore
import LififyFinance
import Testing

extension LififyRuleTests {
    /// Fixed costs and subscriptions turned into yearly amounts.
    @Suite("Fixed costs per year")
    @MainActor
    struct FixedCostYearTests {
        private let now = date(2026, 6, 15)

        @Test func eachCadenceBecomesItsYearlyAmountLargestFirst() async throws {
            try await withTestStore { _ in
                let costs = [
                    FixedCost(name: "Streaming", amountCents: -1_299, cadence: .monthly),
                    FixedCost(name: "Versicherung", amountCents: 24_000, cadence: .yearly),
                    FixedCost(name: "Putzhilfe", amountCents: 4_000, cadence: .biweekly),
                    FixedCost(name: "Zeitung", amountCents: 500, cadence: .weekly)
                ]
                let lines = FixedCostYear.lines(costs: costs, now: now)
                #expect(lines.map(\.name) == ["Putzhilfe", "Zeitung", "Versicherung", "Streaming"])
                #expect(lines.map(\.yearlyCents) == [104_000, 26_000, 24_000, 15_588])
                #expect(lines.last?.monthlyCents == 1_299)
                #expect(FixedCostYear.total(lines) == 169_588)
            }
        }

        @Test func endedInactiveAndSavingsCostsAreLeftOut() async throws {
            try await withTestStore { _ in
                let costs = [
                    FixedCost(name: "Miete", amountCents: 80_000),
                    FixedCost(name: "Altes Abo", amountCents: 999, endChargeDate: date(2026, 5, 1)),
                    FixedCost(name: "Läuft aus", amountCents: 999, endChargeDate: now),
                    FixedCost(name: "Pausiert", amountCents: 500, isActive: false),
                    FixedCost(name: "Sparplan: MSCI World", amountCents: 20_000)
                ]
                let lines = FixedCostYear.lines(costs: costs, now: now)
                #expect(lines.map(\.name) == ["Miete", "Läuft aus"])
            }
        }

        @Test func equalAmountsSortByName() async throws {
            try await withTestStore { _ in
                let costs = [FixedCost(name: "B", amountCents: 100), FixedCost(name: "A", amountCents: 100)]
                #expect(FixedCostYear.lines(costs: costs, now: now).map(\.name) == ["A", "B"])
            }
        }
    }
}
