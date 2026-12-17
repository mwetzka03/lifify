import Foundation
import LififyCore
import LififyFinance
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// A bought knock-out is a purchase at its real price and date; a true gift stays a gift.
    @Suite("Derivative depot import")
    @MainActor
    struct DerivativeDepotImportTests {
        private let product = "DE000FB11UJ8"
        private let title = "Long 1.000,5 Pt."
        private let bought = Date(timeIntervalSince1970: 1_800_000_000)
        private let otherGift = Date(timeIntervalSince1970: 1_790_000_000)

        /// The timeline row of a knock-out buy: the underlying's ISIN, no trade flag.
        private func derivativeBuy() -> TradeRepublicActivity {
            TradeRepublicActivity(
                id: "buy", date: bought, title: title, eventType: "TRADING_TRADE_EXECUTED",
                amountCents: -8650, isin: "US0000000001", trade: false, status: "EXECUTED"
            )
        }

        /// A gift row of another instrument without an ISIN, as the timeline sends gifts.
        private func unrelatedGift() -> TradeRepublicActivity {
            TradeRepublicActivity(
                id: "gift", date: otherGift, title: "Present", eventType: "GIFT_RECEIVED",
                amountCents: 0, isin: "", trade: false, status: "EXECUTED", statementType: "Depotgeschenk"
            )
        }

        @Test func aBoughtDerivativeIsAPurchaseAtItsRealPriceAndDate() {
            let position = TradeRepublicPosition(isin: product, name: title, quantity: 5, averageBuyInCents: 1730)
            let moves = TradeRepublicSync.changes(
                positions: [position], holdings: [], activities: [derivativeBuy(), unrelatedGift()], known: []
            )
            let lot = moves.first { if case .derivativeBuy = $0 { return true }; return false }
            #expect(lot == .derivativeBuy(id: "derivative-\(product)", date: bought, isin: product, name: title, quantity: 5, unitCents: 1730))
            #expect(!moves.contains { if case .grant(_, _, _, let isin, _, _, _, _) = $0 { return isin == product }; return false })
        }

        @Test func aDerivativeWithoutItsTradeIsNeverAGift() {
            let position = TradeRepublicPosition(isin: product, name: title, quantity: 5, averageBuyInCents: 1730)
            let moves = TradeRepublicSync.changes(positions: [position], holdings: [], activities: [unrelatedGift()], known: [])
            #expect(!moves.contains { if case .grant(_, _, _, let isin, _, _, _, _) = $0 { return isin == product }; return false })
            #expect(moves.contains { if case .shares(_, _, let isin, _, _, let unit) = $0 { return isin == product && unit == 1730 }; return false })
        }

        @Test func aRealGiftOfAnotherPositionStaysAGift() {
            let share = TradeRepublicPosition(isin: "US0378331005", name: "Present", quantity: 1, averageBuyInCents: 15_000)
            let moves = TradeRepublicSync.changes(positions: [share], holdings: [], activities: [unrelatedGift()], known: [])
            let gift = moves.first { if case .grant(_, _, _, let isin, _, _, _, let type) = $0 { return isin == "US0378331005" && type == "Depotgeschenk" }; return false }
            #expect(gift != nil)
            if case .grant(_, let date, _, _, _, _, _, _)? = gift { #expect(date == otherGift) }
        }

        @Test func aSecondSyncAddsNothingForTheDerivative() {
            let position = TradeRepublicPosition(isin: product, name: title, quantity: 5, averageBuyInCents: 1730)
            let held = HeldPosition(symbol: product, name: title, quantity: 5, purchasePriceCents: 1730, latestLotDate: bought)
            let moves = TradeRepublicSync.changes(positions: [position], holdings: [held], activities: [derivativeBuy()], known: [])
            #expect(!moves.contains { if case .derivativeBuy = $0 { return true }; return false })
        }

        @Test func theQuoteTimeIsShownWithDateAndMinutes() {
            let time = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 21, minute: 11))!
            #expect(AppDate.numericWithTime(time).contains("21:11") || AppDate.numericWithTime(time).contains("9:11"))
            #expect(AppDate.numericWithTime(time).contains("2026"))
        }
    }
}
