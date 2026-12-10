import Foundation
import LififyCore
import LififyFinance
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Knock-outs from Trade Republic, the IPO allocation, and the depot value of the running period.
    @Suite("Derivatives and IPO")
    @MainActor
    struct DerivativeAndIPOTests {
        /// One timeline row as Trade Republic sends it.
        private func row(_ id: String, title: String, eventType: String, euros: Double, isin: String = "US03703U1079") -> String {
            #"{"id":"\#(id)","timestamp":"2026-11-19T17:15:39.829+0000","title":"\#(title)","icon":"logos/\#(isin)/v2","status":"EXECUTED","amount":{"value":\#(euros),"fractionDigits":2},"eventType":"\#(eventType)"}"#
        }

        @Test func knockOutsWithStrikeTitlesAreNotSharesOfTheUnderlying() {
            let rows = [
                row("short", title: "Short 116,4816 $", eventType: "TRADING_TRADE_EXECUTED", euros: -105.40),
                row("long", title: "Long 25.408,5729 Pt.", eventType: "TRADING_TRADE_EXECUTED", euros: -86.50, isin: "US6311011026"),
                row("stock", title: "Anthropic", eventType: "TRADING_TRADE_EXECUTED", euros: 104.38)
            ]
            let parsed = TradeRepublicTimeline.read(Data(#"{"items":[\#(rows.joined(separator: ","))]}"#.utf8)).items
            let byID = Dictionary(uniqueKeysWithValues: parsed.map { ($0.id, $0) })
            // The knock-outs carry the stock's logo, but they move cash, not Anthropic lots.
            #expect(byID["short"]?.trade == false)
            #expect(byID["long"]?.trade == false)
            #expect(byID["stock"]?.trade == true)
        }

        @Test func anIPOAllocationIsTheBuyAtTheIPOPrice() {
            let allocation = row("ipo", title: "Anthropic", eventType: "IPO_SUBSCRIPTION_ALLOCATION", euros: -76.66)
            let item = TradeRepublicTimeline.read(Data(#"{"items":[\#(allocation)]}"#.utf8)).items.first
            #expect(item?.trade == true)
            #expect(item?.statementType == "Handel")
        }

        @Test func aKnockOutIsValuedFromItsUnderlying() throws {
            let info: [String: Any] = [
                "productGroupType": "knockOutProduct",
                "knocked": false,
                "underlying": ["isin": "US6311011026", "shortName": "Nasdaq 100 Index"],
                "properties": ["strike": 25408.572889, "size": 0.01, "optionType": "long", "currency": "PKT", "underlyingCurrency": "USD"]
            ]
            let long = try #require(DerivativeTerms.read(info, name: "Long 25.408,5729 Pt."))
            #expect(long.indexSymbol == "^NDX")
            #expect(abs(long.value(underlying: 27_000) - 15.914271) < 0.0001)
            #expect(long.value(underlying: 25_000) == 0)
            var short = long
            short.direction = .short
            #expect(abs(short.value(underlying: 25_000) - 4.085729) < 0.0001)
            var knocked = info
            knocked["knocked"] = true
            #expect(DerivativeTerms.read(knocked, name: "Long") == nil)
            var factor = info
            factor["productGroupType"] = "factorCertificate"
            #expect(DerivativeTerms.read(factor, name: "Long Faktor Optionsschein 9") == nil)
        }

        @Test func knockOutTermsComeFromThePortfolioAndSurviveAFinanceBackup() async throws {
            try await withTestStore { _ in
                let json = #"{"categories":[{"categoryType":"derivatives","positions":[{"isin":"DE000FB11UJ8","averageBuyIn":"17.3","netSize":"5.0","name":"Long 25.408,5729 Pt.","derivativeInfo":{"productGroupType":"knockOutProduct","knocked":false,"underlying":{"isin":"US6311011026","shortName":"Nasdaq 100"},"properties":{"strike":25408.572889,"size":0.01,"optionType":"long","currency":"PKT","underlyingCurrency":"USD"}}}]}]}"#
                guard case .positions(let positions) = TradeRepublicPortfolio.read(Data(json.utf8)) else {
                    Issue.record("portfolio unreadable")
                    return
                }
                DerivativeTermsStore.replace(with: positions)
                let stored = try #require(DerivativeTermsStore.terms(for: "DE000FB11UJ8"))
                #expect(stored.strike == 25408.572889)
                #expect(stored.direction == .long)
                #expect(LinkKind.financeRecords.contains(.derivativeTerms))
            }
        }

        @Test func theRunningPeriodValuesTheDepotTodayAndAFutureOneAtItsEnd() {
            let now = date(2026, 12, 9, 12)
            let running = ForecastPeriod(start: date(2026, 12, 1), end: date(2026, 12, 31))
            let coming = ForecastPeriod(start: date(2027, 1, 1), end: date(2027, 1, 31))
            let past = ForecastPeriod(start: date(2026, 11, 1), end: date(2026, 11, 30))
            #expect(running.depotValuationDay(now: now) == now)
            #expect(coming.depotValuationDay(now: now) == coming.end)
            #expect(past.depotValuationDay(now: now) == past.end)
        }

        @Test func onlyAPeriodThatEndedBeforeTodayIsPast() {
            let now = date(2026, 12, 9, 12)
            #expect(ForecastPeriod(start: date(2026, 11, 1), end: date(2026, 11, 30)).isPast(now: now))
            #expect(!ForecastPeriod(start: date(2026, 12, 1), end: date(2026, 12, 9)).isPast(now: now))
            #expect(!ForecastPeriod(start: date(2026, 12, 1), end: date(2026, 12, 31)).isPast(now: now))
            #expect(!ForecastPeriod(start: date(2027, 1, 1), end: date(2027, 1, 31)).isPast(now: now))
        }
    }
}
