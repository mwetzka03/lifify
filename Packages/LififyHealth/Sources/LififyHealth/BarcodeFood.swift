import Foundation
import LififyCore

/// A packaged food read from Open Food Facts: its name, nutrients per 100 g, and serving size.
public struct BarcodeFood: Equatable, Sendable {
    public let barcode: String
    public let name: String
    /// Nutrients per 100 g in the app's units, keyed by ``Nutrient`` raw value.
    public let per100g: [String: Double]
    /// The grams of one serving, when the product names one.
    public let servingGrams: Double?

    /// The nutrients of an amount in grams, in the app's units.
    public func nutrients(grams: Double) -> [String: Double] {
        per100g.mapValues { ($0 * grams / 100 * 10).rounded() / 10 }
    }
}

/// Looks up packaged food by barcode at Open Food Facts.
///
/// Only the barcode is sent, to the public product endpoint; no account and no key. The answer
/// carries nutrients per 100 g in grams (and kcal); micronutrients are converted to mg or µg.
public enum BarcodeLookup {
    /// The product endpoint; the barcode and the wanted fields are added.
    static let endpoint = "https://world.openfoodfacts.org/api/v2/product/"
    /// The fields the app reads, so the answer stays small.
    static let fields = "product_name,product_name_de,brands,nutriments,serving_quantity"

    /// Open Food Facts nutriment keys per app nutrient, with the factor from grams to the app's unit.
    static let mapping: [(nutrient: Nutrient, key: String, factor: Double)] = [
        (.calories, "energy-kcal_100g", 1), (.protein, "proteins_100g", 1),
        (.carbohydrate, "carbohydrates_100g", 1), (.fat, "fat_100g", 1),
        (.saturatedFat, "saturated-fat_100g", 1), (.fiber, "fiber_100g", 1),
        (.omega3, "omega-3-fat_100g", 1), (.omega6, "omega-6-fat_100g", 1),
        (.vitaminD, "vitamin-d_100g", 1_000_000), (.vitaminB12, "vitamin-b12_100g", 1_000_000),
        (.vitaminC, "vitamin-c_100g", 1_000), (.calcium, "calcium_100g", 1_000),
        (.iron, "iron_100g", 1_000), (.magnesium, "magnesium_100g", 1_000)
    ]

    /// Whether a text is a plausible EAN or UPC barcode.
    public static func isBarcode(_ text: String) -> Bool {
        (8...14).contains(text.count) && text.allSatisfy { $0.isASCII && $0.isNumber }
    }

    /// Loads a product, or `nil` when Open Food Facts does not know it.
    ///
    /// - Throws: When the request fails.
    public static func food(barcode: String) async throws -> BarcodeFood? {
        guard isBarcode(barcode), let url = URL(string: "\(endpoint)\(barcode).json?fields=\(fields)") else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 15)
        // Open Food Facts asks apps to name themselves; no personal data goes along.
        request.setValue("Lifify/\(AppVersion.current) (iOS)", forHTTPHeaderField: "User-Agent")
        let (data, _) = try await URLSession.shared.data(for: request)
        return parse(data, barcode: barcode)
    }

    /// Reads a product answer.
    ///
    /// - Parameters:
    ///   - data: The JSON answer of the product endpoint.
    ///   - barcode: The scanned code.
    /// - Returns: The food, or `nil` without a product or without calories.
    public static func parse(_ data: Data, barcode: String) -> BarcodeFood? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let product = root["product"] as? [String: Any],
              let nutriments = product["nutriments"] as? [String: Any] else { return nil }
        var per100g: [String: Double] = [:]
        for entry in mapping {
            guard let value = number(nutriments[entry.key]), value >= 0 else { continue }
            per100g[entry.nutrient.rawValue] = value * entry.factor
        }
        guard per100g[Nutrient.calories.rawValue] != nil else { return nil }
        return BarcodeFood(barcode: barcode, name: name(of: product), per100g: per100g, servingGrams: number(product["serving_quantity"]).flatMap { $0 > 0 ? $0 : nil })
    }

    /// The German name if there is one, else the general name, with the brand in front.
    private static func name(of product: [String: Any]) -> String {
        let names = [product["product_name_de"], product["product_name"]].compactMap { $0 as? String }.filter { !$0.isEmpty }
        let brand = (product["brands"] as? String)?.split(separator: ",").first.map(String.init)
        let base = names.first ?? L("Produkt", "Product")
        guard let brand, !brand.isEmpty, !base.localizedCaseInsensitiveContains(brand) else { return base }
        return "\(brand) \(base)"
    }

    /// A number that the answer may give as a number or a text.
    private static func number(_ value: Any?) -> Double? {
        if let value = value as? Double { return value }
        if let value = value as? Int { return Double(value) }
        if let value = value as? String { return Double(value.replacingOccurrences(of: ",", with: ".")) }
        return nil
    }
}
