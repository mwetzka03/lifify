import Foundation
import LififyCore
import LififyFinance
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The cost ratio (TER) of the depot's funds.
    @Suite("Fund costs")
    @MainActor
    struct FundCostTests {
        /// Inserts one position with a single bought lot.
        private func holding(_ store: TestStore, _ name: String, isin: String, price: Int) -> PortfolioHolding {
            let holding = PortfolioHolding(name: name, symbol: isin, quantity: 10, purchasePriceCents: price, currentPriceCents: price)
            store.context.insert(holding)
            HoldingLotStore.replace([HoldingLot(
                date: days(-5, after: .now), quantity: 10, unitPriceCents: price, amountCents: 10 * price,
                isSale: false, isSavingsPlan: false
            )], holdingID: holding.id)
            return holding
        }

        @Test func theWeightedRatioCountsOnlyFundsWithARatio() {
            let summary = FundCosts.summary([
                FundCostLine(id: "A", name: "Welt", valueCents: 3_000_000, percent: 0.2),
                FundCostLine(id: "B", name: "Schwellenländer", valueCents: 1_000_000, percent: 0.6),
                FundCostLine(id: "C", name: "Unbekannt", valueCents: 5_000_000, percent: nil)
            ])
            #expect(abs((summary.weightedPercent ?? 0) - 0.3) < 0.000_001)
            #expect(summary.yearlyCents == 12_000)
            #expect(summary.missing == ["Unbekannt"])
            #expect(FundCosts.summary([]).weightedPercent == nil)
        }

        @Test func ratiosAreStoredPerISINAndOnlyFundsCount() async throws {
            try await withTestStore { store in
                let world = holding(store, "MSCI World UCITS ETF", isin: "ie00b4l5y983", price: 10_000)
                let stock = holding(store, "Siemens", isin: "DE0007236101", price: 15_000)
                try store.context.save()
                FundCosts.setPercent(0.2, isin: world.symbol)
                FundCosts.setPercent(12, isin: stock.symbol)
                #expect(FundCosts.percent(isin: "IE00B4L5Y983") == 0.2)
                #expect(FundCosts.percent(isin: stock.symbol) == nil)
                let summary = FundCosts.summary(holdings: [world, stock])
                #expect(summary.lines.map(\.name) == ["MSCI World UCITS ETF"])
                #expect(summary.yearlyCents == 200)
                FundCosts.setPercent(nil, isin: world.symbol)
                #expect(FundCosts.percent(isin: world.symbol) == nil)
            }
        }

        @Test func ratiosSurviveAFinanceBackup() async throws {
            try await withTestStore { store in
                FundCosts.setPercent(0.07, isin: "IE00B5BMR087")
                let data = try BackupService.exportAll(context: store.context, scope: .finance, workoutSnapshot: nil)
                FundCosts.setPercent(nil, isin: "IE00B5BMR087")
                try BackupService.restore(data: data, into: store.context)
                #expect(FundCosts.percent(isin: "IE00B5BMR087") == 0.07)
            }
        }
    }
}
