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
    }
}
