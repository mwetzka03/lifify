import Foundation
import LififyCore
import LififyFinance
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Realized results of knock-outs and other derivatives, paired by product title.
    @Suite("Derivative sale results")
    @MainActor
    struct DerivativeSaleResultTests {
        private let checking = UUID()
        private let depot = UUID()

        /// A Trade Republic cash booking of a derivative: buys are expenses, sales income.
        private func cash(_ title: String, _ cents: Int, day: Int, units: Double? = nil) -> LedgerEntry {
            let notes = units.map { "Stück: \($0)" } ?? ""
            return LedgerEntry(
                date: date(2026, 11, day),
                title: title,
                notes: notes,
                amountCents: cents,
                kind: cents < 0 ? .expense : .income,
                accountID: checking
            )
        }

        @Test func aFullSaleGivesProfitOrLoss() {
            let buy = cash("Long 126,39 $", -10_000, day: 2)
            let gain = cash("Long 126,39 $", 13_000, day: 3)
            let economics = DerivativeTrades.saleEconomics(for: gain, entries: [buy, gain])
            #expect(economics?.costCents == 10_000)
            #expect(economics?.differenceCents == 3_000)

            let lossBuy = cash("Short 27.342,43 Pt.", -5_000, day: 4)
            let loss = cash("Short 27.342,43 Pt.", 1_200, day: 5)
            #expect(DerivativeTrades.saleEconomics(for: loss, entries: [buy, gain, lossBuy, loss])?.differenceCents == -3_800)
            #expect(DerivativeTrades.saleEconomics(for: buy, entries: [buy, gain]) == nil)
        }

        @Test func aPartialSaleUsesTheAverageCostOfTheUnits() {
            let first = cash("Long 126,39 $", -1_000, day: 2, units: 10)
            let second = cash("Long 126,39 $", -2_000, day: 3, units: 10)
            let sale = cash("Long 126,39 $", 1_800, day: 4, units: 10)
            let rest = cash("Long 126,39 $", 2_000, day: 5, units: 10)
            let entries = [first, second, sale, rest]
            // Average cost 150 per 10 units: half of 3,000 is 1,500.
            #expect(DerivativeTrades.saleEconomics(for: sale, entries: entries)?.differenceCents == 300)
            #expect(DerivativeTrades.saleEconomics(for: rest, entries: entries)?.differenceCents == 500)
            let closed = DerivativeTrades.closedProducts(entries: entries)
            #expect(closed.count == 1)
            #expect(closed.first?.costCents == 3_000)
            #expect(closed.first?.differenceCents == 800)
        }

        @Test func withoutUnitsASaleClosesTheWholeOpenPosition() {
            let first = cash("Long 126,39 $", -10_000, day: 2)
            let second = cash("Long 126,39 $", -5_000, day: 3)
            let sale = cash("Long 126,39 $", 18_000, day: 4)
            let again = cash("Long 126,39 $", -4_000, day: 5)
            let entries = [first, second, sale, again]
            #expect(DerivativeTrades.saleEconomics(for: sale, entries: entries)?.differenceCents == 3_000)
            // The new buy opens a fresh round, which is not closed yet.
            #expect(DerivativeTrades.closedProducts(entries: entries).count == 1)
        }

        @Test func differentProductsOnTheSameUnderlyingAreNotMixed() {
            let lowBuy = cash("Long 126,39 $", -10_000, day: 2)
            let highBuy = cash("Long 140,00 $", -2_000, day: 2)
            let highSale = cash("Long 140,00 $", 2_500, day: 3)
            let entries = [lowBuy, highBuy, highSale]
            let economics = DerivativeTrades.saleEconomics(for: highSale, entries: entries)
            #expect(economics?.costCents == 2_000)
            #expect(economics?.differenceCents == 500)
            #expect(DerivativeTrades.closedProducts(entries: entries).map(\.title) == ["Long 140,00 $"])
        }

        @Test func noticeTransfersPairByTheirPrefixAndCountInCombinedFinance() {
            let buy = LedgerEntry(date: date(2026, 11, 2), title: "Kauf: Long 126,39 $", amountCents: 10_000, kind: .transfer, fromAccountID: checking, toAccountID: depot)
            let sale = LedgerEntry(date: date(2026, 11, 3), title: "Verkauf: Long 126,39 $", amountCents: 12_500, kind: .transfer, fromAccountID: depot, toAccountID: checking)
            let entries = [buy, sale]
            #expect(DerivativeTrades.saleEconomics(for: sale, entries: entries)?.differenceCents == 2_500)
            #expect(SaleResult.differenceCents(for: sale, category: .portfolioSale, holdings: [], entries: entries) == 2_500)
            let accounts = [Account(id: checking, name: "Giro"), Account(id: depot, name: "Depot", kind: .portfolio)]
            let income = PortfolioCashFlow.lines(kind: .income, entries: entries, accounts: accounts, holdings: [], period: nil, account: nil)
            #expect(income.map(\.signedCents) == [2_500])
        }

        @Test func stockSalesKeepTheirLotResult() async throws {
            try await withTestStore { store in
                let holding = PortfolioHolding(name: "Apple", symbol: "US0378331005", quantity: 0, purchasePriceCents: 500, currentPriceCents: 600)
                store.context.insert(holding)
                let sale = LedgerEntry(date: date(2026, 3, 3), title: "Verkauf: Apple", amountCents: 1_800, kind: .transfer, fromAccountID: depot, toAccountID: checking)
                HoldingLotStore.replace([
                    HoldingLot(date: date(2026, 3, 2), quantity: 2, unitPriceCents: 500, amountCents: -1_000, isSale: false, isSavingsPlan: false),
                    HoldingLot(date: date(2026, 3, 3), quantity: 2, unitPriceCents: 900, amountCents: 1_800, isSale: true, isSavingsPlan: false, ledgerEntryID: sale.id)
                ], holdingID: holding.id)
                #expect(DerivativeTrades.trade(of: sale) == nil)
                let lots = HoldingMaintenance.saleEconomics(for: sale, holdings: [holding])
                #expect(lots?.differenceCents == 800)
                #expect(SaleResult.economics(for: sale, holdings: [holding], entries: [sale]) == lots)
                #expect(DerivativeTrades.closedProducts(entries: [sale]).isEmpty)
            }
        }
    }
}
