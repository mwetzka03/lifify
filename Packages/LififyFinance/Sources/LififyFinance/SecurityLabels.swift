import Foundation
import LififyCore

/// Turns the country names of the holdings files into one name per country.
///
/// iShares writes "United States", Xtrackers "Vereinigte Staaten von Amerika", so the same
/// country showed up twice in the breakdown. Every name is mapped to its ISO region code and
/// shown in the app's language.
public enum CountryNames {
    /// Names the region list does not know, mapped to their ISO code.
    private static let aliases: [String: String] = [
        "vereinigte staaten von amerika": "US", "vereinigte staaten": "US", "usa": "US",
        "united states of america": "US", "grossbritannien": "GB", "uk": "GB", "england": "GB",
        "sud korea": "KR", "sudkorea": "KR", "korea south": "KR", "south korea": "KR",
        "korea republic of": "KR", "russland": "RU", "russia": "RU", "hongkong": "HK",
        "taiwan republic of china": "TW", "niederlande": "NL", "netherlands": "NL",
        "kaimaninseln": "KY", "cayman islands": "KY", "turkei": "TR", "turkiye": "TR"
    ]

    /// Folded English and German names of every region, mapped to their ISO code.
    private static let lookup: [String: String] = {
        var table: [String: String] = [:]
        let english = Locale(identifier: "en_US")
        let german = Locale(identifier: "de_DE")
        for code in Locale.Region.isoRegions.map(\.identifier) where code.count == 2 {
            for locale in [english, german] {
                if let name = locale.localizedString(forRegionCode: code) { table[fold(name)] = code }
            }
        }
        return table.merging(aliases) { _, alias in alias }
    }()

    /// The ISO code of a country name, or `nil` when the name is unknown.
    public static func code(for name: String) -> String? {
        let key = fold(name)
        return lookup[key] ?? lookup[fold(name.replacingOccurrences(of: #"\s*\(.*\)"#, with: "", options: .regularExpression))]
    }

    /// The name of a country in the app's language; an unknown name stays as written.
    public static func display(_ name: String) -> String {
        guard let code = code(for: name) else { return name }
        return display(code: code) ?? name
    }

    /// The name of an ISO code in the app's language.
    public static func display(code: String) -> String? {
        AppDate.locale.localizedString(forRegionCode: code)
    }

    /// The country of an ISIN's issuer from its first two letters, or `nil` for codes that are
    /// no country (such as XS for international bonds or XF for crypto).
    public static func country(ofISIN isin: String) -> String? {
        let code = String(isin.uppercased().prefix(2))
        guard code.count == 2, !["XS", "XF", "XC", "EU", "QS"].contains(code) else { return nil }
        return display(code: code)
    }

    /// Lowercases, removes accents and punctuation, so spellings compare equal.
    static func fold(_ text: String) -> String {
        text.replacingOccurrences(of: "ß", with: "ss")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}

/// Maps the sector names of the holdings files and of Yahoo Finance to the eleven GICS sectors.
///
/// Xtrackers writes German names ("Finanzen"), iShares English GICS names, Yahoo its own
/// ("Financial Services"). Names that fit no sector stay as written.
public enum SectorNames {
    /// The eleven GICS sectors with their German and English label.
    public enum Sector: String, CaseIterable, Sendable {
        case energy, materials, industrials, consumerDiscretionary, consumerStaples, health,
             financials, technology, communication, utilities, realEstate

        /// The label in the app's language.
        public var label: String {
            switch self {
            case .energy: L("Energie", "Energy")
            case .materials: L("Rohstoffe", "Materials")
            case .industrials: L("Industrie", "Industrials")
            case .consumerDiscretionary: L("Nicht-Basiskonsumgüter", "Consumer discretionary")
            case .consumerStaples: L("Basiskonsumgüter", "Consumer staples")
            case .health: L("Gesundheit", "Health care")
            case .financials: L("Finanzen", "Financials")
            case .technology: L("Informationstechnologie", "Information technology")
            case .communication: L("Kommunikation", "Communication")
            case .utilities: L("Versorger", "Utilities")
            case .realEstate: L("Immobilien", "Real estate")
            }
        }
    }

    /// Folded names, as the sources write them, mapped to their sector.
    private static let names: [String: Sector] = [
        "energy": .energy, "energie": .energy,
        "materials": .materials, "basic materials": .materials, "rohstoffe": .materials, "roh hilfs betriebsstoffe": .materials, "grundstoffe": .materials, "materialien": .materials,
        "industrials": .industrials, "industrieunternehmen": .industrials, "industrie": .industrials,
        "consumer discretionary": .consumerDiscretionary, "consumer cyclical": .consumerDiscretionary, "nicht basiskonsumguter": .consumerDiscretionary, "zyklische konsumguter": .consumerDiscretionary, "langlebige konsumguter": .consumerDiscretionary,
        "consumer staples": .consumerStaples, "consumer defensive": .consumerStaples, "basiskonsumguter": .consumerStaples, "nichtzyklische konsumguter": .consumerStaples,
        "health care": .health, "healthcare": .health, "gesundheitswesen": .health, "gesundheit": .health, "gesundheitspflege": .health,
        "financials": .financials, "financial services": .financials, "finanzen": .financials, "finanzwesen": .financials, "finanzdienstleistungen": .financials,
        "information technology": .technology, "technology": .technology, "informationstechnologie": .technology, "it": .technology, "technologie": .technology,
        "communication": .communication, "communication services": .communication, "communications": .communication, "kommunikation": .communication, "kommunikationsdienste": .communication, "telekommunikation": .communication,
        "utilities": .utilities, "versorger": .utilities, "versorgungsbetriebe": .utilities,
        "real estate": .realEstate, "immobilien": .realEstate
    ]

    /// The sector of a name, or `nil` when it fits none.
    public static func sector(for name: String) -> Sector? {
        names[CountryNames.fold(name)]
    }

    /// The sector label in the app's language; a name that fits no sector stays as written.
    public static func display(_ name: String) -> String {
        sector(for: name)?.label ?? name
    }
}

/// What Lifify knows about a single security that has no holdings file: its sector and
/// currency from Yahoo Finance, and whether it is a crypto asset.
public struct SecurityProfile: Codable, Equatable, Sendable {
    public var sector: String?
    public var currency: String?
    public var isCrypto: Bool

    /// Creates a profile.
    public init(sector: String? = nil, currency: String? = nil, isCrypto: Bool = false) {
        self.sector = sector
        self.currency = currency
        self.isCrypto = isCrypto
    }

    /// Whether an ISIN or market type stands for a crypto asset. Trade Republic gives crypto
    /// ISINs starting with XF000.
    public static func isCrypto(isin: String, quoteType: String? = nil) -> Bool {
        isin.uppercased().hasPrefix("XF000") || ["CRYPTOCURRENCY", "CRYPTO"].contains(quoteType?.uppercased() ?? "")
    }
}

/// Keeps the profiles of single securities in a cache file. They are market data that can be
/// loaded again at any time, like the price history, so they are not part of the backup.
@MainActor
public enum SecurityProfileStore {
    private static var cached: [String: SecurityProfile]?

    /// The cache file in the app's own folder.
    private static var file: URL {
        AppFiles.supportDirectory.appendingPathComponent("SecurityProfiles.json")
    }

    /// All stored profiles by ISIN.
    public static func all() -> [String: SecurityProfile] {
        if let cached { return cached }
        let loaded = (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode([String: SecurityProfile].self, from: $0) } ?? [:]
        cached = loaded
        return loaded
    }

    /// The profile of an ISIN; crypto ISINs need no stored profile.
    public static func profile(isin: String) -> SecurityProfile? {
        all()[isin.uppercased()] ?? (SecurityProfile.isCrypto(isin: isin) ? SecurityProfile(isCrypto: true) : nil)
    }

    /// Stores a profile.
    public static func set(_ profile: SecurityProfile, isin: String) {
        var values = all()
        values[isin.uppercased()] = profile
        cached = values
        if let data = StableJSON.data(values) { try? data.write(to: file, options: .atomic) }
    }

    /// Drops the in-memory copy, for tests and a reset.
    public static func clearCache() {
        cached = nil
    }

    /// Loads the profiles of single securities that have none yet. Only the ISIN goes to Yahoo.
    ///
    /// - Parameter isins: The single securities of the depot.
    /// - Returns: Whether a profile was added.
    @discardableResult
    public static func loadMissing(isins: [String]) async -> Bool {
        var added = false
        for isin in Set(isins.map { $0.uppercased() }) where all()[isin] == nil && !SecurityProfile.isCrypto(isin: isin) {
            guard let profile = try? await MarketDataService.profile(isin: isin) else { continue }
            set(profile, isin: isin)
            added = true
        }
        return added
    }
}
