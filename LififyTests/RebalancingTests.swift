import Foundation
import LififyCore
import LififyFinance
import Testing

extension LififyRuleTests {
    /// The depot is compared with a target split per ISIN, and the gaps say what to buy or sell.
    @Suite("Rebalancing")
    @MainActor
    struct RebalancingTests {
        @Test func todaysSplitAddsUpToExactlyOneHundredPercent() {
            let positions: [(isin: String, name: String, valueCents: Int)] = [
                ("A", "Eins", 100_000), ("B", "Zwei", 100_000), ("C", "Drei", 100_000)
            ]
            let split = Rebalancing.currentSplit(Rebalancing.rows(positions: positions, targets: [:]))
            #expect(split.values.reduce(0, +) == 10_000)
            #expect(split.values.allSatisfy { (3_333...3_334).contains($0) })
        }

        @Test func gapsBecomeBuyAndSellAmountsBeyondTheTolerance() {
            let positions: [(isin: String, name: String, valueCents: Int)] = [
                ("IE00B4L5Y983", "MSCI World", 600_000),
                ("IE00B4L5Y983", "MSCI World (Zweitkonto)", 100_000),
                ("IE00BKM4GZ66", "Emerging Markets", 200_000),
                ("IE0007Y8Y157", "Quantum", 100_000)
            ]
            let rows = Rebalancing.rows(positions: positions, targets: ["IE00B4L5Y983": 6_000, "IE00BKM4GZ66": 3_000, "IE0007Y8Y157": 1_000])
            let world = rows.first { $0.id == "IE00B4L5Y983" }
            #expect(world?.valueCents == 700_000)
            #expect(world?.currentBasisPoints == 7_000)
            #expect(world?.tradeCents == -100_000)
            #expect(world?.isOff == true)
            let emerging = rows.first { $0.id == "IE00BKM4GZ66" }
            #expect(emerging?.tradeCents == 100_000)
            let quantum = rows.first { $0.id == "IE0007Y8Y157" }
            #expect(quantum?.isOff == false)
            #expect(Rebalancing.offTarget(rows).count == 2)
            #expect(rows.map(\.id).first == "IE00B4L5Y983")
            let noTargets = Rebalancing.rows(positions: positions, targets: [:])
            #expect(Rebalancing.offTarget(noTargets).isEmpty)
        }

        @Test func targetsArePerISINAndTravelWithTheFinanceBackup() async throws {
            try await withTestStore { _ in
                Rebalancing.setTarget(6_000, for: "IE00B4L5Y983")
                Rebalancing.setTarget(4_000, for: "IE00BKM4GZ66")
                Rebalancing.setTarget(12_000, for: "X")
                #expect(Rebalancing.targets()["X"] == 10_000)
                Rebalancing.setTarget(0, for: "X")
                #expect(Rebalancing.targetSum(Rebalancing.targets()) == 10_000)
                #expect(LinkKind.financeRecords.contains(.rebalanceTarget))
                let records = LinkTable.exportRecords()
                LinkTable.clear(.rebalanceTarget)
                #expect(Rebalancing.targets().isEmpty)
                records.forEach(LinkTable.restore)
                #expect(Rebalancing.targets() == ["IE00B4L5Y983": 6_000, "IE00BKM4GZ66": 4_000])
            }
        }

        @Test func savingsRatesFeedTheUnderweightPositionUntilTheTargetsMeet() {
            let rows = Rebalancing.rows(
                positions: [("A", "Welt", 700_000), ("B", "Schwellenländer", 300_000)],
                targets: ["A": 5_000, "B": 5_000]
            )
            let plan = SavingsRebalance.plan(rows: rows, monthlyCents: 100_000, currentRates: ["A": 70_000, "B": 30_000])
            #expect(plan.months == 4)
            let world = plan.lines.first { $0.id == "A" }
            let emerging = plan.lines.first { $0.id == "B" }
            #expect(world?.catchUpMonthlyCents == 0)
            #expect(emerging?.catchUpMonthlyCents == 100_000)
            #expect(emerging?.currentMonthlyCents == 30_000)
            #expect(world?.keepMonthlyCents == 50_000)
        }

        @Test func partMonthsRoundUpAndTheRatesStillAddUpToThePlanMoney() {
            let rows = Rebalancing.rows(
                positions: [("A", "Welt", 625_000), ("B", "Schwellenländer", 375_000)],
                targets: ["A": 5_000, "B": 5_000]
            )
            let plan = SavingsRebalance.plan(rows: rows, monthlyCents: 100_000, currentRates: [:])
            #expect(plan.months == 3)
            #expect(plan.lines.map(\.catchUpMonthlyCents).sorted() == [8_333, 91_667])
            #expect(plan.lines.reduce(0) { $0 + $1.catchUpMonthlyCents } == 100_000)
        }

        @Test func aBalancedDepotNeedsNoMonthsAndPositionsWithoutTargetGetNothing() {
            let rows = Rebalancing.rows(
                positions: [("A", "Welt", 500_000), ("B", "Schwellenländer", 500_000), ("C", "Altlast", 100_000)],
                targets: ["A": 5_000, "B": 5_000]
            )
            let plan = SavingsRebalance.plan(rows: rows, monthlyCents: 10_001, currentRates: [:])
            #expect(plan.months == 0)
            #expect(plan.sellOnly == ["Altlast"])
            #expect(plan.lines.map(\.id).sorted() == ["A", "B"])
            #expect(plan.lines.reduce(0) { $0 + $1.catchUpMonthlyCents } == 10_001)
            #expect(SavingsRebalance.plan(rows: rows, monthlyCents: 0, currentRates: [:]).months == nil)
        }

        @Test func todaysRatesComeFromActivePlansPerMonth() {
            let plan = { (isin: String, amount: Int, cadence: Cadence, active: Bool) in
                SavingsPlanRecord(
                    id: UUID(), isin: isin, name: isin, amountCents: amount, cadenceRaw: cadence.rawValue,
                    checkingAccountID: UUID(), portfolioAccountID: UUID(), lastExecution: .now, historyThrough: .now, active: active
                )
            }
            let rates = SavingsRebalance.currentRates([
                plan("A", 10_000, .monthly, true), plan("A", 5_000, .biweekly, true),
                plan("B", 120_000, .yearly, true), plan("C", 9_999, .monthly, false)
            ])
            #expect(rates == ["A": 20_000, "B": 10_000])
        }
    }
}
