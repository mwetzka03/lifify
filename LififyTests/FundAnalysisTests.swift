import Foundation
import LififyFinance
import Testing

extension LififyRuleTests {
    /// The overlap of funds and the depot by country, sector, and currency.
    @Suite("Fund analysis")
    struct FundAnalysisTests {
        @Test func holdingsFilesGiveCountrySectorAndCurrency() throws {
            let csv = """
            Emittententicker;Name;Sektor;Anlageklasse;Gewichtung (%);Standort;Marktwährung
            AAPL;APPLE INC;IT;Aktien;"5,10";Vereinigte Staaten;usd
            SAP;SAP;IT;Aktien;"1,00";Deutschland;EUR
            XXX;BARMITTEL;-;Cash;"0,20";-;EUR
            """
            let items = try FundCompositionParser.parse(Data(csv.utf8), fileExtension: "csv")
            #expect(items.first?.country == "Vereinigte Staaten")
            #expect(items.first?.sector == "IT")
            #expect(items.first?.currency == "USD")
            #expect(items.last?.sector == nil)
            let english = try FundCompositionParser.parse(rows: [
                [0: "Name", 1: "ISIN", 2: "Country", 3: "Currency", 4: "Industry Classification", 5: "Weighting"],
                [0: "Microsoft", 1: "US5949181045", 2: "United States", 3: "USD", 4: "Information Technology", 5: "0.05"]
            ])
            #expect(english.first?.country == "United States")
            #expect(english.first?.sector == "Information Technology")
        }

        @Test func storedHoldingsWithoutTheNewColumnsStillRead() throws {
            let old = #"[{"name":"Apple","isin":"US0378331005","ticker":"AAPL","weight":0.05}]"#
            let items = try JSONDecoder().decode([FundConstituent].self, from: Data(old.utf8))
            #expect(items.first?.weight == 0.05)
            #expect(items.first?.country == nil)
        }

        @Test func theDepotSplitsByCountryWithTheUnknownPartLast() {
            let world = [
                FundConstituent(name: "Apple", weight: 0.6, country: "USA"),
                FundConstituent(name: "SAP", weight: 0.3, country: "Deutschland")
            ]
            let positions = [
                LookThroughPosition(name: "Welt", isin: "W", valueCents: 100_000, constituents: world),
                LookThroughPosition(name: "Ohne Spalte", isin: "N", valueCents: 50_000, constituents: [FundConstituent(name: "Apple", weight: 1)]),
                LookThroughPosition(name: "Siemens", isin: "S", valueCents: 50_000)
            ]
            let result = DepotBreakdown.analyze(positions, by: .country, unknownTitle: "?", funds: ["W", "N"])
            // Country names show in the app's language, whatever spelling the file used.
            let expected = [CountryNames.display(code: "US"), CountryNames.display(code: "DE"), "?"]
            #expect(result.lines.map(\.label) == expected)
            #expect(result.lines.map(\.cents) == [60_000, 30_000, 110_000])
            #expect(abs(result.totalFraction - 1) < 0.000_001)
            #expect(result.uncoveredFunds == ["Ohne Spalte"])
        }

        @Test func overlapIsTheSumOfTheSmallerWeightsWithShareClassesMerged() {
            let world = [
                FundConstituent(name: "Alphabet Inc Class A", weight: 0.02),
                FundConstituent(name: "Alphabet Inc Class C", weight: 0.02),
                FundConstituent(name: "Apple", isin: "US0378331005", weight: 0.05),
                FundConstituent(name: "Nestle", weight: 0.01)
            ]
            let tech = [
                FundConstituent(name: "ALPHABET INC-CL A", weight: 0.10),
                FundConstituent(name: "APPLE INC", isin: "US0378331005", weight: 0.03),
                FundConstituent(name: "Nvidia", weight: 0.2)
            ]
            #expect(abs(FundOverlap.overlap(world, tech) - 0.07) < 0.000_001)
            let matrix = FundOverlap.matrix([world, tech])
            #expect(matrix[0][0] == 1)
            #expect(matrix[0][1] == matrix[1][0])
            // The shared companies add up to the overlap, biggest first, with each fund's weight.
            let shared = FundOverlap.sharedCompanies(world, tech)
            #expect(shared.map(\.name) == ["Alphabet Inc Class A", "Apple"])
            #expect(abs(shared[0].firstWeight - 0.04) < 0.000_001 && abs(shared[0].secondWeight - 0.10) < 0.000_001)
            #expect(abs(shared.reduce(0) { $0 + $1.overlap } - FundOverlap.overlap(world, tech)) < 0.000_001)
        }
    }
}
