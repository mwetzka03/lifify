import Foundation
import LififyCore
import LififyFinance
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Targets per asset class, shares within a class, country checks, and merged country and
    /// sector names.
    @Suite("ClassRebalancing")
    @MainActor
    struct ClassRebalancingTests {
        @Test func aClassTargetIsSpreadByTodaysWeightsAndAddsUpExactly() {
            let spread = ClassSplit.scale(current: [:], values: ["A": 300, "B": 100, "C": 200], to: 7_000)
            #expect(spread.values.reduce(0, +) == 7_000)
            #expect(spread["A"] == 3_500)
            #expect(spread["B"] == 1_167 || spread["B"] == 1_166)
        }

        @Test func changingAClassTargetKeepsTheSplitInsideTheClass() {
            // 40 / 20 inside the class stays 2 : 1 when the class goes from 60 % to 90 %.
            let spread = ClassSplit.scale(current: ["A": 4_000, "B": 2_000], values: ["A": 1, "B": 1], to: 9_000)
            #expect(spread == ["A": 6_000, "B": 3_000])
        }

        @Test func aShareOfTheClassBecomesAShareOfTheDepot() {
            #expect(ClassSplit.depotShare(classShare: 5_000, classTarget: 7_000) == 3_500)
            #expect(ClassSplit.classShare(depotShare: 3_500, classTarget: 7_000) == 5_000)
            #expect(ClassSplit.classShare(depotShare: 3_500, classTarget: 0) == 0)
        }

        @Test func classTargetsAreStoredBesideThePositionTargetsWithoutMixingIn() async throws {
            try await withTestStore { _ in
                let rows = Rebalancing.rows(positions: [("ETF1", "World", 800), ("ETF2", "EM", 200), ("BTC", "Bitcoin", 0)], targets: [:])
                let classes: [String: AssetClass] = ["ETF1": .etf, "ETF2": .etf, "BTC": .crypto]
                ClassRebalancing.setClassTarget(9_000, for: .etf, rows: rows, classes: classes)
                ClassRebalancing.setCountryTarget(5_000, code: "us")
                #expect(Rebalancing.targets() == ["ETF1": 7_200, "ETF2": 1_800])
                #expect(ClassRebalancing.classTargets(classes: classes)[.etf] == 9_000)
                #expect(ClassRebalancing.countryTargets() == ["US": 5_000])
                let updated = Rebalancing.rows(positions: [("ETF1", "World", 800), ("ETF2", "EM", 200)], targets: Rebalancing.targets())
                ClassRebalancing.setShareInClass(5_000, row: updated.first { $0.id == "ETF2" }!, classTarget: 9_000)
                #expect(Rebalancing.targets()["ETF2"] == 4_500)
            }
        }

        @Test func positionTargetsSetBeforeClassesStillGiveTheClassTarget() async throws {
            try await withTestStore { _ in
                Rebalancing.setTarget(6_000, for: "ETF1")
                Rebalancing.setTarget(1_000, for: "BTC")
                let targets = ClassRebalancing.classTargets(classes: ["ETF1": .etf, "BTC": .crypto])
                #expect(targets == [.etf: 6_000, .crypto: 1_000])
            }
        }

        @Test func countryNamesOfAllProvidersMergeIntoOne() {
            #expect(CountryNames.code(for: "United States") == "US")
            #expect(CountryNames.code(for: "Vereinigte Staaten von Amerika") == "US")
            #expect(CountryNames.code(for: "Großbritannien (UK)") == "GB")
            #expect(CountryNames.code(for: "Süd Korea") == "KR")
            #expect(CountryNames.code(for: "Japan") == "JP")
            #expect(CountryNames.country(ofISIN: "XF000BTC0017") == nil)
            #expect(SectorNames.sector(for: "Industrieunternehmen") == .industrials)
            #expect(SectorNames.sector(for: "Industrials") == .industrials)
            #expect(SectorNames.sector(for: "Financial Services") == .financials)
            #expect(SectorNames.sector(for: "Abgepackte Lebensmittel & Fleisch") == nil)
        }

        @Test func singleStocksAndCryptoAreNoLongerUnknown() {
            let fundItems = [
                FundConstituent(name: "Apple", isin: "US0378331005", ticker: "AAPL", weight: 0.5, country: "United States", sector: "Information Technology"),
                FundConstituent(name: "Toyota", isin: "JP3633400001", ticker: "7203", weight: 0.5, country: "Japan", sector: "Consumer Discretionary")
            ]
            let germanFund = [FundConstituent(name: "Microsoft", isin: "US5949181045", ticker: "MSFT", weight: 1, country: "Vereinigte Staaten von Amerika", sector: "Informationstechnologie")]
            let positions = [
                LookThroughPosition(name: "World", isin: "IE00B4L5Y983", valueCents: 400, constituents: fundItems),
                LookThroughPosition(name: "US", isin: "IE00BJ0KDR00", valueCents: 200, constituents: germanFund),
                LookThroughPosition(name: "Nvidia", isin: "US67066G1040", valueCents: 200, profile: SecurityProfile(sector: "Technology", currency: "USD")),
                LookThroughPosition(name: "Bitcoin", isin: "XF000BTC0017", valueCents: 100, profile: SecurityProfile(isCrypto: true)),
                LookThroughPosition(name: "Fonds ohne Daten", isin: "IE000YU9K6K2", valueCents: 100)
            ]
            let countries = DepotBreakdown.analyze(positions, by: .country, unknownTitle: "?")
            let us = CountryNames.display(code: "US")
            #expect(countries.lines.filter { $0.label == us }.count == 1)
            #expect(abs((countries.lines.first { $0.label == us }?.fraction ?? 0) - 0.6) < 0.0001)
            #expect(abs((countries.lines.first { $0.isOther }?.fraction ?? 0) - 0.1) < 0.0001)
            #expect(countries.lines.contains { $0.label == L("Krypto", "Crypto") })
            let sectors = DepotBreakdown.analyze(positions, by: .sector, unknownTitle: "?")
            #expect(abs((sectors.lines.first { $0.label == SectorNames.Sector.technology.label }?.fraction ?? 0) - 0.6) < 0.0001)
            let checks = DepotBreakdown.countryChecks(targets: ["US": 5_000, "JP": 4_000], positions: positions)
            #expect(checks.first?.code == "US")
            #expect(checks.first.map { $0.gapPoints < 0 } == true)
            #expect(checks.last?.strongestPosition == "World")
        }

        @Test func percentInputAcceptsCommaAndPointAndRejectsText() {
            #expect(PercentField.percent(from: "12,5") == .some(12.5))
            #expect(PercentField.percent(from: "0.22") == .some(0.22))
            #expect(PercentField.percent(from: "") == .some(nil))
            #expect(PercentField.percent(from: "150") == .some(100))
            #expect(PercentField.percent(from: "abc") == nil)
        }
    }
}
