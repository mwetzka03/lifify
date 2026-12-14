import Foundation
import LififyCore

/// Fills in missing fund cost ratios (TER) from Yahoo Finance, the source the prices already come
/// from. Yahoo's fund profile carries the expense ratio the issuer reports; it needs a session
/// cookie and a "crumb" token, which the first request of a run fetches. A ratio typed by hand is
/// never overwritten, and a fund Yahoo knows no ratio for stays empty for manual entry.
@MainActor
public enum FundCostFetcher {
    /// The crumb of this app run; Yahoo ties it to the cookie in the shared session.
    private static var crumb: String?

    /// Looks up the ratio of every fund without one and stores the ones found.
    ///
    /// - Parameter holdings: All positions; only funds without a ratio are asked for.
    /// - Returns: How many ratios were filled in.
    @discardableResult
    public static func fillMissing(holdings: [PortfolioHolding]) async -> Int {
        guard MarketDataService.refreshesPrices else { return 0 }
        var seen = Set<String>()
        var filled = 0
        for holding in holdings where FundDetection.isFund(holding) && MarketDataService.isValidISIN(holding.symbol) {
            let isin = holding.symbol.uppercased()
            guard seen.insert(isin).inserted, FundCosts.percent(isin: isin) == nil else { continue }
            if let percent = await ratio(for: holding) {
                FundCosts.setPercent(percent, isin: isin)
                filled += 1
            }
        }
        return filled
    }

    /// The ratio of one fund in percent, trying its stored listing first, then up to three others.
    private static func ratio(for holding: PortfolioHolding) async -> Double? {
        var symbols: [String] = []
        if let stored = MarketSymbolStore.symbol(for: holding.id) { symbols.append(stored) }
        if let found = try? await MarketDataService.suggestions(for: holding.symbol) {
            symbols += found.map(\.symbol).filter { !symbols.contains($0) }.prefix(3)
        }
        for symbol in symbols {
            if let percent = await ratio(symbol: symbol) { return percent }
        }
        return nil
    }

    /// Asks Yahoo's fund profile of one listing.
    private static func ratio(symbol: String) async -> Double? {
        guard let token = await sessionCrumb(),
              let encoded = symbol.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://query2.finance.yahoo.com/v10/finance/quoteSummary/\(encoded)?modules=fundProfile,defaultKeyStatistics&crumb=\(token)"),
              let data = try? await get(url)
        else { return nil }
        return parseRatio(data)
    }

    /// Reads the expense ratio in percent from a quote summary, such as 0.2 for "0.20%".
    ///
    /// The fund profile's reported ratio comes first, then the net ratio, then the key statistics.
    /// - Parameter data: The JSON of `/v10/finance/quoteSummary`.
    /// - Returns: The ratio in percent, or nil when none is given or it is outside 0…10 %.
    public nonisolated static func parseRatio(_ data: Data) -> Double? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let summary = root["quoteSummary"] as? [String: Any],
              let result = (summary["result"] as? [[String: Any]])?.first
        else { return nil }
        let fees = (result["fundProfile"] as? [String: Any])?["feesExpensesInvestment"] as? [String: Any]
        let stats = result["defaultKeyStatistics"] as? [String: Any]
        let candidates = [fees?["annualReportExpenseRatio"], fees?["netExpRatio"], stats?["annualReportExpenseRatio"]]
        for candidate in candidates {
            guard let raw = (candidate as? [String: Any])?["raw"] as? Double, raw > 0 else { continue }
            let percent = (raw * 100_000).rounded() / 1_000
            if percent <= 10 { return percent }
        }
        return nil
    }

    /// The crumb for this run: a first call sets Yahoo's cookie, the second returns the token.
    private static func sessionCrumb() async -> String? {
        if let crumb { return crumb }
        if let cookieURL = URL(string: "https://fc.yahoo.com") { _ = try? await get(cookieURL, acceptsAnyStatus: true) }
        guard let url = URL(string: "https://query2.finance.yahoo.com/v1/test/getcrumb"),
              let data = try? await get(url),
              let text = String(data: data, encoding: .utf8),
              !text.isEmpty, !text.contains("<")
        else { return nil }
        crumb = text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)
        return crumb
    }

    /// Loads a URL with the browser-like agent the other Yahoo calls use.
    private static func get(_ url: URL, acceptsAnyStatus: Bool = false) async throws -> Data {
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 Lifify/\(AppVersion.current)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 20
        let (data, response) = try await URLSession.shared.data(for: request)
        if !acceptsAnyStatus, let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return data
    }
}
