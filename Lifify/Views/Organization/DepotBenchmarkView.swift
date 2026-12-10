import Charts
import LififyCore
import LififyFinance
import SwiftData
import SwiftUI

/// The depot's time-weighted return against the MSCI World over a chosen period.
struct DepotBenchmarkView: View {
    @Query private var holdings: [PortfolioHolding]
    @State private var period = BenchmarkPeriod.year
    @State private var index: [String: Int] = [:]
    @State private var failed = false
    @Environment(\.colorScheme) private var scheme
    @AppStorage(AppPalette.storageKey) private var paletteRaw = AppPalette.green.rawValue

    /// The style color for the depot's curve, so it does not fall back to system blue.
    private var accent: Color {
        AppLook.accent(AppAppearance(scheme), palette: AppPalette.resolved(paletteRaw)).color()
    }

    var body: some View {
        let points = DepotBenchmark.compare(
            positions: DepotBenchmark.positions(holdings: holdings), index: index,
            startKey: period.start(now: FinanceClock.now).dayKey
        )
        AppForm {
            Section {
                Picker(L("Zeitraum", "Period"), selection: $period) {
                    ForEach(BenchmarkPeriod.allCases) { Text(label($0)).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            if let last = points.last {
                summary(last)
                chart(points)
            } else {
                Section {
                    Text(placeholder).foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(L("Vergleich mit MSCI World", "Benchmark MSCI World"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadIndex() }
    }

    /// Both returns of the period and their gap.
    private func summary(_ last: BenchmarkPoint) -> some View {
        Section {
            LabeledContent(L("Depot (zeitgewichtet)", "Depot (time-weighted)")) { percentText(last.depot - 1) }
            LabeledContent("MSCI World") { percentText(last.index - 1) }
            LabeledContent(L("Unterschied", "Difference")) { percentText(last.depot - last.index, points: true) }
        } footer: {
            Text(L(
                "Zeitgewichtet: Ein- und Auszahlungen zählen nicht als Gewinn, so ist das Depot mit dem Index vergleichbar. Den MSCI World misst der iShares Core MSCI World (EUNL, Xetra) in Euro mit wieder angelegten Dividenden. Verkaufte und gelöschte Positionen fehlen; Ausschüttungen aufs Konto zählen nicht mit.",
                "Time-weighted: deposits and withdrawals do not count as gain, so the depot compares with the index. The MSCI World is measured by iShares Core MSCI World (EUNL, Xetra) in euros with dividends reinvested. Sold and deleted positions are missing; payouts to the account are not counted."
            ))
        }
    }

    /// The two curves of the period.
    private func chart(_ points: [BenchmarkPoint]) -> some View {
        Section {
            Chart(points) { point in
                let day = Date(dayKey: point.dayKey) ?? .now
                LineMark(x: .value("Tag", day), y: .value("%", (point.depot - 1) * 100))
                    .foregroundStyle(by: .value("Reihe", L("Depot", "Depot")))
                LineMark(x: .value("Tag", day), y: .value("%", (point.index - 1) * 100))
                    .foregroundStyle(by: .value("Reihe", "MSCI World"))
            }
            .chartForegroundStyleScale([L("Depot", "Depot"): accent, "MSCI World": Color.secondary])
            .frame(height: 220)
        }
    }

    /// A signed percent, green above zero and red below.
    private func percentText(_ value: Double, points: Bool = false) -> some View {
        let number = (value * 100).formatted(.number.precision(.fractionLength(1)).sign(strategy: .always()))
        return Text(points ? L("\(number) Pkt.", "\(number) pts") : "\(number) %")
            .monospacedDigit()
            .foregroundStyle(value >= 0 ? Color.green : Color.red)
    }

    /// The text while nothing can be shown yet.
    private var placeholder: String {
        if failed { return L("Die Indexkurse ließen sich nicht laden.", "The index prices could not be loaded.") }
        if index.isEmpty { return L("Indexkurse werden geladen …", "Loading index prices …") }
        return L("Für diesen Zeitraum gibt es keine Depotwerte.", "There are no depot values for this period.")
    }

    /// The period's short label.
    private func label(_ period: BenchmarkPeriod) -> String {
        switch period {
        case .month: L("1 M", "1 M")
        case .yearToDate: L("YTD", "YTD")
        case .year: L("1 J", "1 Y")
        case .threeYears: L("3 J", "3 Y")
        case .fiveYears: L("5 J", "5 Y")
        }
    }

    /// Loads the index closes once per visit.
    private func loadIndex() async {
        guard index.isEmpty, MarketDataService.refreshesPrices else { return }
        do {
            index = try await MarketDataService.euroCloses(symbol: DepotBenchmark.indexSymbol)
        } catch {
            failed = true
        }
    }
}
