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
                ClassRebalancing.setShareInClass(5_000, row: updated.first { $0.id == "ETF2" }!, classes: classes)
                #expect(Rebalancing.targets()["ETF2"] == 4_500)
            }
        }

        /// Saves a share within the class the way the screen does: rows and class targets read
        /// fresh from storage before each save.
        private func saveShare(_ share: Int, of isin: String, positions: [(isin: String, name: String, valueCents: Int)],
                               classes: [String: AssetClass]) {
            let rows = Rebalancing.rows(positions: positions, targets: Rebalancing.targets())
            ClassRebalancing.setShareInClass(share, row: rows.first { $0.id == isin }!, classes: classes)
        }

        /// The share of a position within its class, as the screen shows it.
        private func shownShare(of isin: String, classes: [String: AssetClass]) -> Int {
            let classTarget = ClassRebalancing.classTargets(classes: classes)[classes[isin]!] ?? 0
            return ClassSplit.classShare(depotShare: Rebalancing.targets()[isin] ?? 0, classTarget: classTarget)
        }

        @Test func typingAShareInAClassWithOnePositionKeepsTheClassTarget() async throws {
            try await withTestStore { _ in
                // Targets set before class targets existed: the class targets follow from them.
                Rebalancing.setTarget(9_000, for: "W")
                Rebalancing.setTarget(1_000, for: "B")
                let classes: [String: AssetClass] = ["W": .etf, "B": .crypto]
                let positions = [(isin: "W", name: "Welt", valueCents: 900), (isin: "B", name: "Bitcoin", valueCents: 100)]
                // Saved again and again, as return, focus loss, and leaving the screen used to.
                for _ in 0..<4 { saveShare(1_000, of: "B", positions: positions, classes: classes) }
                #expect(ClassRebalancing.classTargets(classes: classes) == [.etf: 9_000, .crypto: 1_000])
                #expect(Rebalancing.targets()["B"] == 100)
                #expect(shownShare(of: "B", classes: classes) == 1_000)
            }
        }

        @Test func typingSharesInAClassWithSeveralPositionsNeverGrowsPast100Percent() async throws {
            try await withTestStore { _ in
                Rebalancing.setTarget(4_000, for: "W")
                Rebalancing.setTarget(2_000, for: "E")
                Rebalancing.setTarget(2_000, for: "U")
                Rebalancing.setTarget(2_000, for: "B")
                let classes: [String: AssetClass] = ["W": .etf, "E": .etf, "U": .etf, "B": .crypto]
                let positions = [(isin: "W", name: "Welt", valueCents: 400), (isin: "E", name: "EM", valueCents: 200),
                                 (isin: "U", name: "USA", valueCents: 200), (isin: "B", name: "Bitcoin", valueCents: 200)]
                for _ in 0..<3 {
                    saveShare(6_000, of: "W", positions: positions, classes: classes)
                    saveShare(2_000, of: "E", positions: positions, classes: classes)
                    saveShare(2_000, of: "U", positions: positions, classes: classes)
                }
                #expect(ClassRebalancing.classTargets(classes: classes)[.etf] == 8_000)
                #expect(Rebalancing.targets() == ["W": 4_800, "E": 1_600, "U": 1_600, "B": 2_000])
                #expect(Rebalancing.targetSum(Rebalancing.targets()) == 10_000)
                let shown = ["W", "E", "U"].map { shownShare(of: $0, classes: classes) }
                #expect(shown == [6_000, 2_000, 2_000])
            }
        }

        @Test func freezingKeepsStoredClassTargetsAndTheTargetsThemselves() async throws {
            try await withTestStore { _ in
                Rebalancing.setTarget(7_000, for: "W")
                let classes: [String: AssetClass] = ["W": .etf]
                #expect(ClassRebalancing.freezeClassTargets(classes: classes) == [.etf: 7_000])
                Rebalancing.setTarget(5_000, for: "W")
                // Now stored, the class target no longer follows the position, and freezing again
                // leaves it as it is.
                #expect(ClassRebalancing.freezeClassTargets(classes: classes) == [.etf: 7_000])
                #expect(Rebalancing.targets() == ["W": 5_000])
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

        @Test func euroInputReadsCentsAndKeepsAnEmptyFieldApart() {
            #expect(EuroField.cents(from: "12,50") == .some(1_250))
            #expect(EuroField.cents(from: "") == .some(nil))
            #expect(EuroField.cents(from: "abc") == nil)
        }

        @Test func anAnchorFixesTheTargetDepotAndIsNeverTraded() {
            let rows = Rebalancing.rows(
                positions: [("W", "Welt", 1_000_000), ("E", "Schwellenländer", 600_000)],
                targets: ["W": 5_000, "E": 5_000], anchor: "W"
            )
            let world = rows.first { $0.id == "W" }
            #expect(world?.isAnchor == true)
            #expect(world?.tradeCents == 0)
            #expect(world?.isOff == false)
            // 1,000,000 ÷ 50 % = 2,000,000, so emerging should hold 1,000,000.
            #expect(rows.first { $0.id == "E" }?.tradeCents == 400_000)
            let free = Rebalancing.rows(positions: [("W", "Welt", 1_000_000), ("E", "Schwellenländer", 600_000)],
                                        targets: ["W": 5_000, "E": 5_000])
            #expect(free.first { $0.id == "E" }?.tradeCents == 200_000)
        }

        @Test func countryTargetsShiftWeightInsideAClassButKeepTheClassTarget() {
            let classes: [String: AssetClass] = ["W": .etf, "U": .etf, "B": .crypto]
            let exposure: [String: [String: Double]] = ["W": ["US": 0.7], "U": ["US": 1.0]]
            let targets = CountryWeighting.distribute(
                values: ["W": 500_000, "U": 500_000, "B": 50_000], classes: classes,
                classTargets: [.etf: 9_500, .crypto: 500], exposure: exposure, countryTargets: ["US": 7_000]
            )
            #expect((targets["W"] ?? 0) + (targets["U"] ?? 0) == 9_500)
            #expect(targets["B"] == 500)
            #expect((targets["W"] ?? 0) > (targets["U"] ?? 0))
            let reached = CountryWeighting.projected(weights: targets.mapValues(Double.init), exposure: exposure, codes: ["US"])
            #expect(abs((reached["US"] ?? 0) - 7_000) < 30)
        }

        @Test func warningsNameMissedClassAndCountryTargets() {
            let warnings = CountryWeighting.warnings(
                targets: ["W": 6_000, "B": 300], classes: ["W": .etf, "B": .crypto],
                classTargets: [.etf: 6_000, .crypto: 500], exposure: ["W": ["US": 0.7]],
                countryTargets: ["US": 3_000, "JP": 8_000], labels: ["US": "USA"], tolerance: 25
            )
            #expect(warnings.contains(.classSum(6_500)))
            #expect(warnings.contains(.classSplit(.crypto, 6_000)))
            #expect(warnings.contains(.country(label: "USA", projected: 4_200, target: 3_000)))
            #expect(warnings.contains(.countrySum(11_000)))
            #expect(!warnings.contains { if case .classSplit(.etf, _) = $0 { true } else { false } })
        }

        @Test func optionsAreStoredBesideTheTargetsAndTravelWithTheBackup() async throws {
            try await withTestStore { _ in
                Rebalancing.setTarget(6_000, for: "W")
                #expect(RebalanceOptions.toleranceBasisPoints == 25)
                RebalanceOptions.toleranceBasisPoints = 50
                RebalanceOptions.anchor = "W"
                RebalanceOptions.anchorWeeklyCents = 2_500
                RebalanceOptions.weeklyBudgetCents = 15_000
                RebalanceOptions.savesStocks = true
                #expect(Rebalancing.targets() == ["W": 6_000])
                #expect(RebalanceOptions.savedClasses == [.etf, .stock])
                let records = LinkTable.exportRecords()
                LinkTable.clear(.rebalanceTarget)
                #expect(RebalanceOptions.anchor == nil)
                records.forEach(LinkTable.restore)
                #expect(RebalanceOptions.toleranceBasisPoints == 50)
                #expect(RebalanceOptions.anchor == "W")
                #expect(RebalanceOptions.anchorWeeklyCents == 2_500)
                #expect(RebalanceOptions.weeklyBudgetCents == 15_000)
                RebalanceOptions.anchor = nil
                #expect(RebalanceOptions.anchor == nil)
            }
        }
    }
}
