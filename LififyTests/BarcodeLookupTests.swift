import Foundation
import LififyCore
import LififyHealth
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Reading packaged food from Open Food Facts answers.
    @Suite("Barcode lookup")
    struct BarcodeLookupTests {
        private let answer = #"""
        {"code":"4000417025005","product":{"product_name":"Vollmilch Schokolade","brands":"Ritter Sport, Alfred Ritter",
         "serving_quantity":"16.7","nutriments":{"energy-kcal_100g":536,"proteins_100g":"6,3","fat_100g":31,
         "carbohydrates_100g":56,"calcium_100g":0.2,"vitamin-d_100g":0.0000012,"fiber_100g":-1}},"status":1}
        """#

        @Test func nutrientsAreConvertedToTheAppsUnits() throws {
            let food = try #require(BarcodeLookup.parse(Data(answer.utf8), barcode: "4000417025005"))
            #expect(food.name == "Ritter Sport Vollmilch Schokolade")
            #expect(food.servingGrams == 16.7)
            #expect(food.per100g["calories"] == 536)
            #expect(food.per100g["protein"] == 6.3)
            #expect(food.per100g["calcium"] == 200)
            #expect(abs((food.per100g["vitaminD"] ?? 0) - 1.2) < 0.000_1)
            #expect(food.per100g["fiber"] == nil)
            let eaten = food.nutrients(grams: 25)
            #expect(eaten["calories"] == 134)
            #expect(eaten["fat"] == 7.8)
        }

        @Test func unknownProductsAndBadCodesGiveNothing() {
            #expect(BarcodeLookup.parse(Data(#"{"status":0,"status_verbose":"product not found"}"#.utf8), barcode: "1") == nil)
            #expect(BarcodeLookup.parse(Data(#"{"product":{"product_name":"Wasser","nutriments":{}}}"#.utf8), barcode: "1") == nil)
            #expect(BarcodeLookup.isBarcode("4000417025005"))
            #expect(!BarcodeLookup.isBarcode("12345"))
            #expect(!BarcodeLookup.isBarcode("40004170250A5"))
        }
    }
}
