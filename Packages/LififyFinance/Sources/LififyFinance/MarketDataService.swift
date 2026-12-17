import Foundation
import LififyCore
import SwiftData

/// A security found by search.
public struct StockSuggestion: Identifiable, Hashable {
    public let symbol: String
    public let name: String
    public let exchange: String

    public var id: String { symbol }

    public init(symbol: String, name: String, exchange: String) {
        self.symbol = symbol
        self.name = name
        self.exchange = exchange
    }
}

/// Stores symbol, previous close, and purchase date per holding.
@MainActor
public enum HoldingMarketStore {
    /// The stored market values of one holding.
    public struct Values: Equatable {
        public var symbol: String?
        public var previousCloseCents: Int?
        public var purchaseDate: Date?

        public init(symbol: String? = nil, previousCloseCents: Int? = nil, purchaseDate: Date? = nil) {
            self.symbol = symbol
            self.previousCloseCents = previousCloseCents
            self.purchaseDate = purchaseDate
        }
    }

    private static var cached: [UUID: Values]?
    /// Changes whenever a stored value changes, so calculations know when to repeat.
    public private(set) static var cacheRevision = 0

    /// Drops the in-memory copy.
    public static func clearCache() {
        cached = nil
        cacheRevision &+= 1
    }

    /// Returns a holding's values.
    public static func values(for holdingID: UUID) -> Values {
        snapshot()[holdingID] ?? Values()
    }

    /// Changes a holding's values and removes an empty row.
    public static func update(_ holdingID: UUID, _ change: (inout Values) -> Void) {
        var map = snapshot()
        var values = map[holdingID] ?? Values()
        change(&values)
        let empty = values == Values()
        map[holdingID] = empty ? nil : values
        cached = map
        cacheRevision &+= 1
        guard let context = LififyDatabase.sideContext else { return }
        let descriptor = FetchDescriptor<StoredHoldingMarket>(predicate: #Predicate { $0.holdingID == holdingID })
        let row = (try? context.fetch(descriptor))?.first
        if empty {
            if let row { context.delete(row) }
        } else if let row {
            row.symbol = values.symbol
            row.previousCloseCents = values.previousCloseCents
            row.purchaseDate = values.purchaseDate
        } else {
            context.insert(StoredHoldingMarket(
                holdingID: holdingID,
                symbol: values.symbol,
                previousCloseCents: values.previousCloseCents,
                purchaseDate: values.purchaseDate
            ))
        }
        LififyDatabase.saveSide()
    }

    /// Reads all values.
    private static func snapshot() -> [UUID: Values] {
        if let cached { return cached }
        var map: [UUID: Values] = [:]
        for row in LififyDatabase.rows(FetchDescriptor<StoredHoldingMarket>()) {
            map[row.holdingID] = Values(
                symbol: row.symbol,
                previousCloseCents: row.previousCloseCents,
                purchaseDate: row.purchaseDate
            )
        }
        cached = map
        return map
    }
}

/// The market symbol of a holding.
@MainActor
public enum MarketSymbolStore {
    /// Returns the symbol.
    public static func symbol(for holdingID: UUID) -> String? {
        HoldingMarketStore.values(for: holdingID).symbol
    }

    /// Stores the symbol.
    public static func set(_ symbol: String, for holdingID: UUID) {
        HoldingMarketStore.update(holdingID) { $0.symbol = symbol }
    }

    /// Removes the symbol.
    public static func remove(for holdingID: UUID) {
        HoldingMarketStore.update(holdingID) { $0.symbol = nil }
    }
}

/// A current price with its previous close.
public struct MarketQuote {
    public let priceCents: Int
    public let previousCloseCents: Int?
    /// The time Yahoo Finance gives for this price (`regularMarketTime`).
    public let quoteTime: Date?

    public init(priceCents: Int, previousCloseCents: Int?, quoteTime: Date? = nil) {
        self.priceCents = priceCents
        self.previousCloseCents = previousCloseCents
        self.quoteTime = quoteTime
    }
}

/// Daily euro closing prices per position, a cache refilled by every price update.
///
/// Each position has its own file under `PriceHistory` in the app's folder, read only when that
/// position is valued. Until 0.6.0 all histories sat in one UserDefaults entry; with every Trade
/// Republic import adding new positions it grew to megabytes that iOS read and rewrote with every
/// setting, which slowed the start.
@MainActor
public enum HistoricalPriceStore {
    /// The former UserDefaults entry, moved once by ``moveLegacyEntry(keeping:)``.
    static let legacyKey = "lifify.historicalPrices"
    private static var cached: [String: [String: Int]] = [:]
    private static var orderedPrices: [String: [(key: String, cents: Int)]] = [:]
    public private(set) static var cacheRevision = 0

    /// Drops the in-memory copy.
    public static func clearCache() {
        cached = [:]
        orderedPrices = [:]
        cacheRevision &+= 1
    }

    /// Returns the price of a day.
    public static func cents(for holdingID: UUID, dayKey: String) -> Int? {
        prices(for: holdingID.uuidString)[dayKey]
    }

    /// Returns the latest price on or before a day.
    public static func nearestCents(for holdingID: UUID, onOrBefore dayKey: String) -> Int? {
        let rows = orderedRows(for: holdingID)
        guard !rows.isEmpty else { return nil }
        var low = 0
        var high = rows.count - 1
        var found: Int?
        while low <= high {
            let mid = (low + high) / 2
            if rows[mid].key <= dayKey {
                found = rows[mid].cents
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        return found
    }

    /// Replaces a holding's prices.
    public static func replace(_ prices: [String: Int], holdingID: UUID) {
        let id = holdingID.uuidString
        if prices.isEmpty {
            try? FileManager.default.removeItem(at: file(for: id))
        } else if let data = try? JSONEncoder().encode(prices) {
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try? data.write(to: file(for: id), options: .atomic)
        }
        cached[id] = prices
        orderedPrices[id] = nil
        cacheRevision &+= 1
    }

    /// Removes a holding's prices.
    public static func remove(for holdingID: UUID) {
        replace([:], holdingID: holdingID)
    }

    /// Deletes the histories of positions that no longer exist. A Trade Republic import rebuilds
    /// its positions with new identifiers, so without this the old histories would pile up.
    ///
    /// - Parameter ids: The identifiers of every position in the database.
    /// - Returns: How many histories were deleted.
    @discardableResult
    public static func prune(keeping ids: Set<UUID>) -> Int {
        let kept = Set(ids.map(\.uuidString))
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        var removed = 0
        for name in names where name.hasSuffix(".json") {
            let id = String(name.dropLast(5))
            guard !kept.contains(id) else { continue }
            try? FileManager.default.removeItem(at: file(for: id))
            cached[id] = nil
            orderedPrices[id] = nil
            removed += 1
        }
        if removed > 0 { cacheRevision &+= 1 }
        return removed
    }

    /// Moves the histories of existing positions out of the former UserDefaults entry into their
    /// files and deletes the entry. It runs once; later launches find no entry and do nothing.
    ///
    /// - Parameter ids: The identifiers of every position in the database.
    public static func moveLegacyEntry(keeping ids: Set<UUID>) {
        guard let data = AppDefaults.store.data(forKey: legacyKey) else { return }
        let map = (try? JSONDecoder().decode([String: [String: Int]].self, from: data)) ?? [:]
        for id in ids {
            if let prices = map[id.uuidString], !prices.isEmpty, !FileManager.default.fileExists(atPath: file(for: id.uuidString).path) {
                replace(prices, holdingID: id)
            }
        }
        AppDefaults.store.removeObject(forKey: legacyKey)
    }

    /// The folder of the price files.
    private static var folder: URL {
        AppFiles.supportDirectory.appendingPathComponent("PriceHistory", isDirectory: true)
    }

    /// The price file of one position.
    private static func file(for id: String) -> URL {
        folder.appendingPathComponent("\(id).json")
    }

    /// Reads one position's prices, from memory after the first read.
    private static func prices(for id: String) -> [String: Int] {
        if let known = cached[id] { return known }
        let loaded = (try? Data(contentsOf: file(for: id)))
            .flatMap { try? JSONDecoder().decode([String: Int].self, from: $0) } ?? [:]
        cached[id] = loaded
        return loaded
    }

    /// Returns all stored closes of a holding by day key.
    public static func allCents(for holdingID: UUID) -> [String: Int] {
        prices(for: holdingID.uuidString)
    }

    /// Returns a holding's prices sorted by day.
    private static func orderedRows(for holdingID: UUID) -> [(key: String, cents: Int)] {
        let id = holdingID.uuidString
        if let rows = orderedPrices[id] { return rows }
        let rows = prices(for: id).map { (key: $0.key, cents: $0.value) }.sorted { $0.key < $1.key }
        orderedPrices[id] = rows
        return rows
    }
}

/// The previous close of a holding.
@MainActor
public enum PreviousCloseStore {
    /// Returns the previous close.
    public static func cents(for holdingID: UUID) -> Int? {
        HoldingMarketStore.values(for: holdingID).previousCloseCents
    }

    /// Stores the previous close.
    public static func set(_ cents: Int, for holdingID: UUID) {
        HoldingMarketStore.update(holdingID) { $0.previousCloseCents = cents }
    }

    /// Removes the previous close.
    public static func remove(for holdingID: UUID) {
        HoldingMarketStore.update(holdingID) { $0.previousCloseCents = nil }
    }
}

/// The first purchase date of a holding.
@MainActor
public enum HoldingPurchaseDateStore {
    /// Returns the date.
    public static func date(for holdingID: UUID) -> Date? {
        HoldingMarketStore.values(for: holdingID).purchaseDate
    }

    /// Stores the date.
    public static func set(_ date: Date, for holdingID: UUID) {
        HoldingMarketStore.update(holdingID) { $0.purchaseDate = date }
    }

    /// Removes the date.
    public static func remove(for holdingID: UUID) {
        HoldingMarketStore.update(holdingID) { $0.purchaseDate = nil }
    }
}

/// Loads quotes and history from Yahoo Finance.
@MainActor
public enum MarketDataService {
    /// Turned off in tests, so they never depend on live prices or the network.
    public static var refreshesPrices = true
    /// Prices older than this are loaded again when the app returns to the foreground.
    public nonisolated static let staleAfter: TimeInterval = 15 * 60
    /// The `AppDefaults` key of the time of the last refresh that loaded prices. A cache value,
    /// not a setting, so it stays out of the backup.
    static let lastRefreshKey = "lifify.prices.lastRefresh"
    /// The `AppDefaults` key of the latest quote time the price provider reported. A cache value, so it
    /// stays out of the backup and is empty until the first refresh after an update.
    static let lastQuoteTimeKey = "lifify.prices.lastQuoteTime"
    /// The `AppDefaults` key of the oldest quote time the provider reported in the last refresh. Same rules
    /// as ``lastQuoteTimeKey``: a cache value, kept out of the backup, empty until the first refresh.
    static let oldestQuoteTimeKey = "lifify.prices.oldestQuoteTime"
    /// Whether a refresh is running, so a return to the app does not start a second one.
    private static var isRefreshing = false

    /// The time of the last refresh that loaded prices, or `nil` before the first one.
    public static var lastRefresh: Date? {
        AppDefaults.store.object(forKey: lastRefreshKey) as? Date
    }

    /// The newest quote time the price provider reported in the last refresh, or `nil` when it gave none.
    public static var lastQuoteTime: Date? {
        AppDefaults.store.object(forKey: lastQuoteTimeKey) as? Date
    }

    /// The oldest quote time the price provider reported in the last refresh, or `nil` when it gave none.
    public static var oldestQuoteTime: Date? {
        AppDefaults.store.object(forKey: oldestQuoteTimeKey) as? Date
    }

    /// Stores the oldest and the newest quote time of a refresh that loaded prices.
    ///
    /// Without any times nothing is stored, so the times of the last refresh that had some stay in place,
    /// matching the prices that are still shown.
    ///
    /// - Parameter times: The quote times of all loaded positions.
    public static func recordQuoteTimes(_ times: [Date]) {
        guard let newest = times.max(), let oldest = times.min() else { return }
        AppDefaults.store.set(newest, forKey: lastQuoteTimeKey)
        AppDefaults.store.set(oldest, forKey: oldestQuoteTimeKey)
    }

    /// Says whether prices are old enough to be loaded again.
    ///
    /// - Parameters:
    ///   - lastRefresh: The time of the last refresh that loaded prices.
    ///   - now: The current time.
    ///   - maxAge: How old prices may be.
    /// - Returns: `true` without a refresh, when it is at least `maxAge` old, or when it lies in
    ///   the future because the clock was set back.
    nonisolated public static func isStale(lastRefresh: Date?, now: Date, maxAge: TimeInterval = staleAfter) -> Bool {
        guard let lastRefresh else { return true }
        let age = now.timeIntervalSince(lastRefresh)
        return age >= maxAge || age < 0
    }

    /// Refreshes prices when the last refresh is older than ``staleAfter`` and none is running.
    /// Called when the app returns to the foreground: before, prices changed only on a cold
    /// launch, so an app kept in the background showed yesterday's prices all morning.
    public static func refreshIfStale(holdings: [PortfolioHolding], context: ModelContext) async {
        guard !isRefreshing, isStale(lastRefresh: lastRefresh, now: .now) else { return }
        await refresh(holdings: holdings, context: context)
    }

    /// One position's loaded market data, applied together with all others.
    private struct LoadedPrice {
        var holding: PortfolioHolding
        var priceCents: Int
        var previousCloseCents: Int?
        var history: [String: Int]
        var quoteTime: Date?
    }

    /// Refreshes prices and history of the holdings.
    ///
    /// Everything is loaded first and then written in one step: changing each position as soon
    /// as its price arrived made every open screen reload its queries once per position.
    public static func refresh(holdings: [PortfolioHolding], context: ModelContext) async {
        guard refreshesPrices else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        let loaded = await loadPrices(for: holdings)
        apply(loaded, context: context)
        // The provider's own times, not the time this refresh started: the oldest and newest of all positions.
        recordQuoteTimes(loaded.compactMap(\.quoteTime))
        // A refresh that loaded nothing (offline) is not recorded, so the next return tries again.
        if !loaded.isEmpty || !holdings.contains(where: { isQuoteable($0.symbol) }) {
            AppDefaults.store.set(Date.now, forKey: lastRefreshKey)
        }
        await refreshScenarioRates(holdings: holdings)
        await refreshPlanNames()
    }

    /// Loads the current price and history of each quotable position without changing it.
    ///
    /// - Parameter holdings: The positions to price.
    /// - Returns: The loaded values of every position Yahoo Finance answered for.
    private static func loadPrices(for holdings: [PortfolioHolding]) async -> [LoadedPrice] {
        var results: [LoadedPrice] = []
        var fxRates: [String: [String: Double]] = [:]
        for holding in holdings where isQuoteable(holding.symbol) {
            // A knock-out has no quote of its own; it is valued from its underlying instead.
            if let terms = DerivativeTermsStore.terms(for: holding.symbol) {
                if let value = try? await derivativeValue(terms) {
                    results.append(LoadedPrice(holding: holding, priceCents: value.cents, history: [:], quoteTime: value.quoteTime))
                }
                continue
            }
            if let history = try? await history(for: holding, fxRates: fxRates) {
                fxRates = history.fxRates
                results.append(LoadedPrice(holding: holding, priceCents: history.priceCents, previousCloseCents: history.previousCloseCents, history: history.history, quoteTime: history.quoteTime))
            } else if let quote = try? await currentQuote(for: holding) {
                results.append(LoadedPrice(holding: holding, priceCents: quote.priceCents, previousCloseCents: quote.previousCloseCents, history: [:], quoteTime: quote.quoteTime))
            }
        }
        return results
    }

    /// Writes the loaded prices into the positions and their stores, and saves once.
    private static func apply(_ loaded: [LoadedPrice], context: ModelContext) {
        guard !loaded.isEmpty else { return }
        let now = Date.now
        for item in loaded {
            if !item.history.isEmpty {
                HistoricalPriceStore.replace(item.history, holdingID: item.holding.id)
            }
            if let previous = item.previousCloseCents {
                PreviousCloseStore.set(previous, for: item.holding.id)
            }
            if item.holding.currentPriceCents != item.priceCents {
                item.holding.currentPriceCents = item.priceCents
            }
            item.holding.updatedAt = priceTime(quote: item.quoteTime, fetchedAt: now)
        }
        try? context.save()
    }

    /// The time a position's price stands for: the provider's quote time, or the
    /// fetch time when the provider gives none.
    ///
    /// Since 0.7.1 a position's `updatedAt` holds this time, so the detail view shows
    /// how current the price is rather than when the refresh ran.
    public static func priceTime(quote: Date?, fetchedAt: Date) -> Date {
        quote ?? fetchedAt
    }

    /// Gives savings plans that only carry an ISIN the fund's name from Yahoo Finance.
    ///
    /// Trade Republic leaves the name out for plans whose fund is not held yet.
    public static func refreshPlanNames() async {
        guard refreshesPrices else { return }
        for plan in SavingsPlanStore.all() where SavingsPlanNames.isPlaceholder(plan.name, isin: plan.isin) {
            guard let name = try? await suggestions(for: plan.isin).first?.name,
                  !SavingsPlanNames.isPlaceholder(name, isin: plan.isin) else { continue }
            var named = plan
            named.name = name
            SavingsPlanStore.upsert(named)
        }
    }

    /// Loads ten years of monthly prices and stores each position's type and yearly return.
    /// It runs only while the return scenario is on.
    public static func refreshScenarioRates(holdings: [PortfolioHolding]) async {
        guard refreshesPrices, ReturnScenario.isEnabled else { return }
        for holding in holdings where isValidISIN(holding.symbol) {
            guard let symbol = try? await scenarioSymbol(for: holding),
                  let series = try? await chartSeries(symbol: symbol, range: "10y", interval: "1mo")
            else { continue }
            let result = ReturnScenario.historicReturn(points: series.points, now: FinanceClock.now)
            ReturnScenario.store(
                ScenarioRate(annual: result.annual, basis: result.basis, isETF: series.instrumentType?.uppercased() == "ETF"),
                for: holding.symbol
            )
        }
    }

    /// Finds the market symbol of a position.
    private static func scenarioSymbol(for holding: PortfolioHolding) async throws -> String {
        if let stored = MarketSymbolStore.symbol(for: holding.id) { return stored }
        guard let match = preferred(try await suggestions(for: holding.symbol)) else {
            throw MarketDataError.instrumentNotFound
        }
        return match.symbol
    }

    /// Returns the current euro price of an ISIN.
    public static func currentPriceCents(for isin: String) async throws -> Int {
        try await quote(for: isin).priceCents
    }

    /// Returns the quote of an ISIN.
    public static func quote(for isin: String) async throws -> MarketQuote {
        let matches = try await suggestions(for: isin)
        guard let match = preferred(matches) else { throw MarketDataError.instrumentNotFound }
        return try await quote(for: match)
    }

    /// Returns the quote of a found security.
    public static func quote(for suggestion: StockSuggestion) async throws -> MarketQuote {
        try await quote(forMarketSymbol: suggestion.symbol)
    }

    /// Searches listings for an ISIN or crypto ticker.
    public static func suggestions(for isin: String) async throws -> [StockSuggestion] {
        let normalizedISIN = isin
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
        guard isQuoteable(normalizedISIN) else { throw MarketDataError.invalidISIN }

        var queries = [normalizedISIN]
        if let ticker = cryptoTicker(from: normalizedISIN) {
            queries.append("\(ticker)-EUR")
            queries.append(ticker)
        }
        var mapped: [(suggestion: StockSuggestion, listed: Bool)] = []
        var lastError: Error = MarketDataError.instrumentNotFound
        for query in queries {
            let urls = ["https://query1.finance.yahoo.com/v1/finance/search", "https://query2.finance.yahoo.com/v1/finance/search"].compactMap { host -> URL? in
                var components = URLComponents(string: host)
                components?.queryItems = [
                    URLQueryItem(name: "q", value: query),
                    URLQueryItem(name: "quotesCount", value: "8"),
                    URLQueryItem(name: "newsCount", value: "0")
                ]
                return components?.url
            }
            do {
                let search: YahooSearchResponse = try await requestFirst(urls)
                let rows: [(suggestion: StockSuggestion, listed: Bool)] = search.quotes.compactMap { quote in
                    guard let symbol = quote.symbol, !symbol.isEmpty else { return nil }
                    let type = (quote.quoteType ?? "").uppercased()
                    guard ["EQUITY", "ETF", "MUTUALFUND", "CRYPTOCURRENCY", "CRYPTO", "ECC"].contains(type) else {
                        return nil
                    }
                    return (
                        StockSuggestion(
                            symbol: symbol,
                            name: quote.longname ?? quote.shortname ?? symbol,
                            exchange: quote.exchDisp ?? quote.exchange ?? ""
                        ),
                        quote.isYahooFinance != false
                    )
                }
                mapped.append(contentsOf: rows)
                if !rows.isEmpty, query != normalizedISIN { break }
            } catch {
                lastError = error
            }
        }
        var unique: [(suggestion: StockSuggestion, listed: Bool)] = []
        var seenSymbols = Set<String>()
        for row in mapped {
            if seenSymbols.insert(row.suggestion.symbol.uppercased()).inserted {
                unique.append(row)
            }
        }
        let listed = unique.filter(\.listed).map(\.suggestion)
        let result = listed.isEmpty ? unique.map(\.suggestion) : listed
        if result.isEmpty { throw lastError }
        return result
    }

    /// Prefer a German listing. Lang & Schwarz has no public price API, so Xetra,
    /// Frankfurt, gettex and Tradegate on Yahoo are the practical source.
    private static func preferred(_ matches: [StockSuggestion]) -> StockSuggestion? {
        matches.sorted { lhs, rhs in
            let left = listingScore(lhs)
            let right = listingScore(rhs)
            if left != right { return left > right }
            return lhs.symbol < rhs.symbol
        }.first
    }

    /// Ranks a listing, so the most useful one comes first.
    private static func listingScore(_ item: StockSuggestion) -> Int {
        let symbol = item.symbol.uppercased()
        let exchange = item.exchange.uppercased()
        var score = 0
        if symbol.hasSuffix("-EUR") { score += 90 }
        if symbol.hasSuffix(".DE") { score += 80 }
        if symbol.hasSuffix(".F") || symbol.hasSuffix(".SG") || symbol.hasSuffix(".MU")
            || symbol.hasSuffix(".DU") || symbol.hasSuffix(".HM") || symbol.hasSuffix(".BE") {
            score += 40
        }
        let german = ["XETRA", "GER", "FRANKFURT", "GETTEX", "TRADEGATE", "STUTTGART", "LANG", "LSX"]
        if german.contains(where: { exchange.contains($0) || symbol.contains($0) }) { score += 30 }
        return score
    }

    /// Returns the current euro price of a found security.
    public static func currentPriceCents(for suggestion: StockSuggestion) async throws -> Int {
        try await quote(for: suggestion).priceCents
    }

    /// The euro value of one piece of a knock-out from its underlying's current price.
    ///
    /// - Parameter terms: The product's direction, strike, ratio, and underlying.
    /// - Returns: The inner value of one piece in euro cents.
    /// - Throws: When neither the index symbol nor the ISIN search finds the underlying's price.
    static func derivativeCents(_ terms: DerivativeTerms) async throws -> Int {
        try await derivativeValue(terms).cents
    }

    /// The euro value of one piece of a knock-out together with the underlying's quote time.
    static func derivativeValue(_ terms: DerivativeTerms) async throws -> (cents: Int, quoteTime: Date?) {
        let symbol: String
        if let index = terms.indexSymbol {
            symbol = index
        } else {
            guard let match = preferred(try await suggestions(for: terms.underlyingISIN)) else { throw MarketDataError.instrumentNotFound }
            symbol = match.symbol
        }
        let quote = try await chart(symbol: symbol)
        guard var price = quote.price, price > 0 else { throw MarketDataError.priceUnavailable }
        let quoted = (quote.currency ?? "EUR").uppercased()
        // Points carry the index's own currency. A strike in dollars needs the price in dollars,
        // also when the search found a euro listing of the underlying.
        let strikeCurrency = terms.underlyingCurrency == "PKT" ? quoted : terms.underlyingCurrency
        if strikeCurrency != quoted {
            let conversion = try await chart(symbol: "\(quoted)\(strikeCurrency)=X")
            guard let rate = conversion.price, rate > 0 else { throw MarketDataError.currencyConversionUnavailable }
            price *= rate
        }
        let cents = try await euroCents(for: terms.value(underlying: price), sourceCurrency: strikeCurrency)
        return (cents, quote.quoteTime)
    }

    /// Loads and converts a quote.
    private static func quote(forMarketSymbol symbol: String) async throws -> MarketQuote {
        let quote = try await chart(symbol: symbol)
        guard let price = quote.price, price > 0 else { throw MarketDataError.priceUnavailable }
        let priceCents = try await euroCents(for: price, sourceCurrency: quote.currency ?? "EUR")
        let previousCents: Int?
        if let previous = quote.previousClose, previous > 0 {
            previousCents = try await euroCents(for: previous, sourceCurrency: quote.currency ?? "EUR")
        } else {
            previousCents = nil
        }
        return MarketQuote(priceCents: priceCents, previousCloseCents: previousCents, quoteTime: quote.quoteTime)
    }

    /// Converts a price to euro cents.
    private static func euroCents(for price: Double, sourceCurrency: String) async throws -> Int {
        let currency = sourceCurrency.uppercased()
        let euroPrice: Double
        if currency == "EUR" {
            euroPrice = price
        } else {
            let baseCurrency: String
            let basePrice: Double
            if sourceCurrency == "GBp" || currency == "GBX" {
                baseCurrency = "GBP"
                basePrice = price / 100
            } else {
                baseCurrency = currency
                basePrice = price
            }
            let conversion = try await chart(symbol: "\(baseCurrency)EUR=X")
            guard let rate = conversion.price, rate > 0 else {
                throw MarketDataError.currencyConversionUnavailable
            }
            euroPrice = basePrice * rate
        }
        return Int((euroPrice * 100).rounded())
    }

    /// Says whether a quote can be requested for the value.
    public static func isQuoteable(_ value: String) -> Bool {
        isValidISIN(value) || cryptoTicker(from: value) != nil
    }

    /// Trade Republic crypto instruments use XF… identifiers. Some of them also pass the ISIN checksum.
    public static func cryptoTicker(from isin: String) -> String? {
        let value = isin.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard value.count == 12, value.hasPrefix("XF") else { return nil }
        let ticker = value.dropFirst(2).drop(while: { $0.isNumber }).prefix(while: { $0.isLetter })
        return ticker.count >= 3 ? String(ticker) : nil
    }

    /// Checks an ISIN's form and check digit.
    public static func isValidISIN(_ value: String) -> Bool {
        let value = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
        guard value.count == 12 else { return false }
        let scalars = Array(value.unicodeScalars)
        let isASCIILetter: (UnicodeScalar) -> Bool = { (65...90).contains($0.value) }
        let isASCIIDigit: (UnicodeScalar) -> Bool = { (48...57).contains($0.value) }
        guard scalars.allSatisfy({ isASCIILetter($0) || isASCIIDigit($0) }),
              scalars.prefix(2).allSatisfy(isASCIILetter),
              scalars.last.map(isASCIIDigit) == true
        else {
            return false
        }

        var digits: [Int] = []
        for scalar in scalars {
            if isASCIIDigit(scalar) {
                digits.append(Int(scalar.value - 48))
            } else {
                let number = Int(scalar.value - 55)
                digits.append(number / 10)
                digits.append(number % 10)
            }
        }
        let checksum = digits.reversed().enumerated().reduce(0) { total, item in
            let (index, digit) = item
            let value = index.isMultiple(of: 2) ? digit : digit * 2
            return total + value / 10 + value % 10
        }
        return checksum.isMultiple(of: 10)
    }

    /// Loads the quote of a holding.
    private static func currentQuote(for holding: PortfolioHolding) async throws -> MarketQuote {
        if let stored = MarketSymbolStore.symbol(for: holding.id) {
            if let quote = try? await quote(forMarketSymbol: stored) {
                return quote
            }
            MarketSymbolStore.remove(for: holding.id)
        }
        let matches = try await suggestions(for: holding.symbol)
        guard let match = preferred(matches) else { throw MarketDataError.instrumentNotFound }
        let quote = try await quote(for: match)
        MarketSymbolStore.set(match.symbol, for: holding.id)
        return quote
    }

    /// Loads a holding's price history in euros.
    private static func history(
        for holding: PortfolioHolding,
        fxRates: [String: [String: Double]]
    ) async throws -> (history: [String: Int], priceCents: Int, previousCloseCents: Int?, quoteTime: Date?, fxRates: [String: [String: Double]]) {
        let series = try await series(for: holding)
        let converted = try await euroHistory(series, fxRates: fxRates)
        return (converted.history, converted.priceCents, converted.previousCloseCents, series.quoteTime, converted.fxRates)
    }

    /// Loads five years of daily closes of a market symbol in euro cents, such as the benchmark index.
    public static func euroCloses(symbol: String) async throws -> [String: Int] {
        let series = try await chartSeries(symbol: symbol, range: "5y")
        return try await euroHistory(series, fxRates: [:]).history
    }

    /// Loads a holding's raw price series.
    private static func series(for holding: PortfolioHolding) async throws -> YahooSeries {
        if let stored = MarketSymbolStore.symbol(for: holding.id) {
            if let series = try? await chartSeries(symbol: stored, range: "5y") {
                return series
            }
            MarketSymbolStore.remove(for: holding.id)
        }
        let matches = try await suggestions(for: holding.symbol)
        guard let match = preferred(matches) else { throw MarketDataError.instrumentNotFound }
        let series = try await chartSeries(symbol: match.symbol, range: "5y")
        MarketSymbolStore.set(match.symbol, for: holding.id)
        return series
    }

    /// Converts a price series to euros.
    private static func euroHistory(
        _ series: YahooSeries,
        fxRates: [String: [String: Double]]
    ) async throws -> (history: [String: Int], priceCents: Int, previousCloseCents: Int?, fxRates: [String: [String: Double]]) {
        let currency = series.currency ?? "EUR"
        let loadedRates = await fxDayRates(currency: currency, cache: fxRates)
        let rates = DayRates(loadedRates.rates)
        let history = await euroPoints(series.points, currency: currency, rates: rates)
        let latestPrice = series.marketPrice ?? series.points.last?.price
        guard let latestPrice, latestPrice > 0 else { throw MarketDataError.priceUnavailable }
        let todayKey = Date.now.dayKey
        var latestCents = euroCents(price: latestPrice, currency: currency, dayKey: todayKey, rates: rates)
        if latestCents == nil {
            latestCents = try? await euroCents(for: latestPrice, sourceCurrency: currency)
        }
        guard let latestCents else { throw MarketDataError.currencyConversionUnavailable }
        let previousPrice = series.previousClose
        let previousCents = previousPrice.flatMap { euroCents(price: $0, currency: currency, dayKey: todayKey, rates: rates) }
        return (history, latestCents, previousCents, loadedRates.cache)
    }

    /// Converts every point of a series to euro cents by day. It runs off the main thread: five
    /// years of daily prices for each position took seconds there during the start.
    ///
    /// - Parameters:
    ///   - points: The series' closing prices.
    ///   - currency: The series' currency.
    ///   - rates: The daily euro rates of that currency.
    /// - Returns: Euro cents by day key.
    nonisolated private static func euroPoints(_ points: [(date: Date, price: Double)], currency: String, rates: DayRates) async -> [String: Int] {
        var history: [String: Int] = [:]
        history.reserveCapacity(points.count)
        for point in points {
            let key = point.date.dayKey
            guard let cents = euroCents(price: point.price, currency: currency, dayKey: key, rates: rates) else { continue }
            history[key] = cents
        }
        return history
    }

    /// Converts one price with that day's rate.
    nonisolated private static func euroCents(price: Double, currency: String, dayKey: String, rates: DayRates) -> Int? {
        guard price > 0 else { return nil }
        let code = currency.uppercased()
        let (base, value): (String, Double)
        if currency == "GBp" || code == "GBX" {
            base = "GBP"
            value = price / 100
        } else {
            base = code
            value = price
        }
        if base == "EUR" {
            return Int((value * 100).rounded())
        }
        guard let rate = rates.rate(onOrBefore: dayKey), rate > 0 else {
            return nil
        }
        return Int((value * rate * 100).rounded())
    }

    /// Loads daily exchange rates.
    private static func fxDayRates(
        currency: String,
        cache: [String: [String: Double]]
    ) async -> (rates: [String: Double], cache: [String: [String: Double]]) {
        let code = currency.uppercased()
        let base = (currency == "GBp" || code == "GBX") ? "GBP" : code
        if base == "EUR" { return ([:], cache) }
        if let cached = cache[base] { return (cached, cache) }
        var stored = cache
        guard let series = try? await chartSeries(symbol: "\(base)EUR=X", range: "5y") else {
            stored[base] = [:]
            return ([:], stored)
        }
        var rates: [String: Double] = [:]
        for point in series.points where point.price > 0 {
            rates[point.date.dayKey] = point.price
        }
        stored[base] = rates
        return (rates, stored)
    }

    /// Loads the current chart values.
    private static func chart(symbol: String) async throws -> YahooChartQuote {
        let series = try await chartSeries(symbol: symbol, range: "5d")
        return YahooChartQuote(
            price: series.marketPrice ?? series.points.last?.price,
            previousClose: series.previousClose,
            currency: series.currency,
            quoteTime: series.quoteTime
        )
    }

    /// The sector and currency of a single security, from the same search and chart requests
    /// the prices use. Only the ISIN is sent.
    ///
    /// - Parameter isin: The security's ISIN.
    /// - Returns: Its profile; the sector stays `nil` when Yahoo names none.
    /// - Throws: An error when Yahoo knows no listing.
    public static func profile(isin: String) async throws -> SecurityProfile {
        var components = URLComponents(string: "https://query1.finance.yahoo.com/v1/finance/search")
        components?.queryItems = [
            URLQueryItem(name: "q", value: isin), URLQueryItem(name: "quotesCount", value: "3"), URLQueryItem(name: "newsCount", value: "0")
        ]
        guard let url = components?.url else { throw MarketDataError.invalidISIN }
        let search: YahooSearchResponse = try await requestFirst([url])
        guard let quote = search.quotes.first(where: { $0.symbol?.isEmpty == false }), let symbol = quote.symbol else {
            throw MarketDataError.instrumentNotFound
        }
        let currency = try? await chartSeries(symbol: symbol, range: "5d").currency
        return SecurityProfile(
            sector: quote.sector, currency: currency?.uppercased(),
            isCrypto: SecurityProfile.isCrypto(isin: isin, quoteType: quote.quoteType)
        )
    }

    /// The close the "today" change is measured against.
    ///
    /// In order: Yahoo's `previousClose` when it sends one; then the daily closes. When the last
    /// candle is not from today in the exchange's time zone, nothing has traded today yet, so the
    /// last close itself is the previous close and today's change is zero; taking the close
    /// before it would compare with the day before yesterday. Otherwise it is the second to last
    /// close. Yahoo's `chartPreviousClose` is the close before the first candle of the requested
    /// range, so it is only used when the range holds a single candle; for a range of years it is
    /// a price from years ago.
    ///
    /// - Parameters:
    ///   - reported: Yahoo's `previousClose`, sent only for short ranges.
    ///   - chartPrevious: Yahoo's `chartPreviousClose`.
    ///   - closes: The daily closes with their candle times, oldest first.
    ///   - timeZone: The exchange's time zone; without it the candle day is not compared.
    ///   - now: The current time.
    /// - Returns: The previous close, or `nil` when none is known.
    nonisolated public static func previousClose(
        reported: Double?, chartPrevious: Double? = nil, closes: [(date: Date, price: Double)],
        timeZone: TimeZone?, now: Date
    ) -> Double? {
        if let reported, reported > 0 { return reported }
        guard let last = closes.last else { return nil }
        if let timeZone, !isSameDay(last.date, now, in: timeZone) { return last.price }
        if closes.count >= 2 { return closes[closes.count - 2].price }
        return chartPrevious.flatMap { $0 > 0 ? $0 : nil }
    }

    /// Says whether two times fall on the same calendar day in a time zone.
    nonisolated private static func isSameDay(_ first: Date, _ second: Date, in timeZone: TimeZone) -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.isDate(first, inSameDayAs: second)
    }

    /// Loads a chart series for a range.
    nonisolated private static func chartSeries(symbol: String, range: String, interval: String = "1d") async throws -> YahooSeries {
        var allowed = CharacterSet.urlPathAllowed
        allowed.insert(charactersIn: "=")
        let encoded = symbol.addingPercentEncoding(withAllowedCharacters: allowed) ?? symbol
        let urls = [
            "https://query1.finance.yahoo.com/v8/finance/chart/\(encoded)?interval=\(interval)&range=\(range)",
            "https://query2.finance.yahoo.com/v8/finance/chart/\(encoded)?interval=\(interval)&range=\(range)"
        ].compactMap(URL.init(string:))
        let response: YahooChartResponse = try await requestFirst(urls)
        guard let result = response.chart.result?.first else { throw MarketDataError.priceUnavailable }
        let closes = result.indicators?.quote?.first?.close ?? []
        let stamps = result.timestamp ?? []
        var points: [(date: Date, price: Double)] = []
        for (stamp, close) in zip(stamps, closes) {
            guard let close, close > 0 else { continue }
            points.append((Date(timeIntervalSince1970: TimeInterval(stamp)), close))
        }
        return YahooSeries(
            currency: result.meta.currency,
            points: points,
            marketPrice: result.meta.regularMarketPrice,
            previousClose: previousClose(
                reported: result.meta.previousClose, chartPrevious: result.meta.chartPreviousClose, closes: points,
                timeZone: result.meta.exchangeTimezoneName.flatMap(TimeZone.init(identifier:)), now: .now
            ),
            instrumentType: result.meta.instrumentType,
            quoteTime: result.meta.regularMarketTime.map { Date(timeIntervalSince1970: TimeInterval($0)) }
        )
    }

    /// Tries several URLs until one answers.
    nonisolated private static func requestFirst<Response: Decodable>(_ urls: [URL]) async throws -> Response {
        var last: Error = MarketDataError.requestFailed
        for url in urls {
            do { return try await request(url) }
            catch { last = error }
        }
        throw last
    }

    /// Requests and decodes JSON.
    nonisolated private static func request<Response: Decodable>(_ url: URL) async throws -> Response {
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 Lifify/\(AppVersion.current)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 25
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, 200..<300 ~= http.statusCode else {
            throw MarketDataError.requestFailed
        }
        return try JSONDecoder().decode(Response.self, from: data)
    }
}

/// Daily exchange rates with their days in order, so a day without its own rate finds the last
/// earlier one by binary search instead of scanning every rate.
private struct DayRates: Sendable {
    private let byDay: [String: Double]
    private let days: [String]

    init(_ rates: [String: Double]) {
        byDay = rates
        days = rates.keys.sorted()
    }

    /// The rate of the day, or of the last earlier day that has one.
    func rate(onOrBefore day: String) -> Double? {
        if let exact = byDay[day] { return exact }
        var low = 0
        var high = days.count - 1
        var found: String?
        while low <= high {
            let mid = (low + high) / 2
            if days[mid] <= day {
                found = days[mid]
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        return found.flatMap { byDay[$0] }
    }
}

/// Yahoo search response.
private struct YahooSearchResponse: Decodable {
    let quotes: [YahooSearchQuote]
}

/// One Yahoo search hit.
private struct YahooSearchQuote: Decodable {
    let symbol: String?
    let quoteType: String?
    let isYahooFinance: Bool?
    let longname: String?
    let shortname: String?
    let exchange: String?
    let exchDisp: String?
    let sector: String?
}

/// Yahoo chart response.
private struct YahooChartResponse: Decodable {
    let chart: YahooChart
}

/// The chart container.
private struct YahooChart: Decodable {
    let result: [YahooChartResult]?
}

/// One chart result.
private struct YahooChartResult: Decodable {
    let meta: YahooChartMeta
    let timestamp: [Int]?
    let indicators: YahooIndicators?

    /// The chart's field names.
    private enum CodingKeys: String, CodingKey {
        case meta, timestamp, indicators
    }

    /// Decodes a result and tolerates missing series.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        meta = try container.decode(YahooChartMeta.self, forKey: .meta)
        if let stamps = try? container.decode([Int].self, forKey: .timestamp) {
            timestamp = stamps
        } else if let stamps = try? container.decode([Double].self, forKey: .timestamp) {
            timestamp = stamps.map { Int($0) }
        } else {
            timestamp = nil
        }
        indicators = try? container.decode(YahooIndicators.self, forKey: .indicators)
    }
}

/// The chart's indicators.
private struct YahooIndicators: Decodable {
    let quote: [YahooIndicatorQuote]?
}

/// The chart's closing prices.
private struct YahooIndicatorQuote: Decodable {
    let close: [Double?]?
}

/// A price series with its currency.
private struct YahooSeries {
    let currency: String?
    let points: [(date: Date, price: Double)]
    let marketPrice: Double?
    let previousClose: Double?
    let instrumentType: String?
    /// The provider's time of the latest price.
    let quoteTime: Date?
}

/// The chart's metadata.
private struct YahooChartMeta: Decodable {
    let instrumentType: String?
    let regularMarketPrice: Double?
    /// The time of the latest price in Unix seconds.
    let regularMarketTime: Int?
    /// The previous trading day's close; Yahoo sends it only for short ranges.
    let previousClose: Double?
    /// The close before the first candle of the requested range.
    let chartPreviousClose: Double?
    /// The exchange's time zone, such as "Europe/Berlin", to tell whether a candle is today's.
    let exchangeTimezoneName: String?
    let currency: String?
}

/// A price with currency and previous close.
private struct YahooChartQuote {
    let price: Double?
    let previousClose: Double?
    let currency: String?
    let quoteTime: Date?
}

/// The reasons a quote is unavailable.
private enum MarketDataError: Error {
    case invalidISIN
    case instrumentNotFound
    case priceUnavailable
    case currencyConversionUnavailable
    case requestFailed
}

/// Keeps a savings plan's readable name when a source only knows its ISIN.
@MainActor
public enum SavingsPlanNames {
    /// Says whether a name is only the ISIN or empty.
    public static func isPlaceholder(_ name: String, isin: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || trimmed.caseInsensitiveCompare(isin) == .orderedSame || MarketDataService.isValidISIN(trimmed)
    }

    /// The name to store: the new one, unless it is a placeholder and a real one exists.
    public static func keep(_ current: String, over incoming: String, isin: String) -> String {
        isPlaceholder(incoming, isin: isin) && !isPlaceholder(current, isin: isin) ? current : incoming
    }
}
