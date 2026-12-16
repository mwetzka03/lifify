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
    @AppStyle private var style

    /// The style color for the depot's curve, so it does not fall back to system blue.
    private var accent: Color {
        style.accent
    }

    var body: some View {
        let points = DepotBenchmark.compare(
            positions: DepotBenchmark.positions(holdings: holdings), index: index,
            startKey: period.start(now: FinanceClock.now).dayKey
        )
        AppForm {
            Section {
                Picker(Strings.General.period, selection: $period) {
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
        .navigationTitle(Strings.Finance.benchmarkMsciWorld)
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadIndex() }
    }

    /// Both returns of the period and their gap.
    private func summary(_ last: BenchmarkPoint) -> some View {
        Section {
            LabeledContent(Strings.Finance.depotTimeWeighted) { percentText(last.depot - 1) }
            LabeledContent("MSCI World") { percentText(last.index - 1) }
            LabeledContent(Strings.Finance.difference2) { percentText(last.depot - last.index, points: true) }
        } header: {
            InfoHeader(Strings.Finance.returnInThePeriod, info: Strings.Finance.timeWeightedDepositsAndWithdrawalsDo)
        }
    }

    /// The two curves of the period.
    private func chart(_ points: [BenchmarkPoint]) -> some View {
        Section {
            Chart(points) { point in
                let day = Date(dayKey: point.dayKey) ?? .now
                LineMark(x: .value("Tag", day), y: .value("%", (point.depot - 1) * 100))
                    .foregroundStyle(by: .value("Reihe", Strings.Finance.depot))
                LineMark(x: .value("Tag", day), y: .value("%", (point.index - 1) * 100))
                    .foregroundStyle(by: .value("Reihe", "MSCI World"))
            }
            .chartForegroundStyleScale([Strings.Finance.depot: accent, "MSCI World": Color.secondary])
            .frame(height: 220)
            .chartDrawIn()
        }
    }

    /// A signed percent, green above zero and red below.
    private func percentText(_ value: Double, points: Bool = false) -> some View {
        let number = (value * 100).formatted(.number.precision(.fractionLength(1)).sign(strategy: .always()))
        return Text(points ? Strings.Finance.pts(number) : "\(number) %")
            .monospacedDigit()
            .foregroundStyle(value >= 0 ? Color.green : Color.red)
    }

    /// The text while nothing can be shown yet.
    private var placeholder: String {
        if failed { return Strings.Finance.theIndexPricesCouldNotBe }
        if index.isEmpty { return Strings.Finance.loadingIndexPrices }
        return Strings.Finance.thereAreNoDepotValuesFor
    }

    /// The period's short label.
    private func label(_ period: BenchmarkPeriod) -> String {
        switch period {
        case .month: Strings.Finance.n1M
        case .yearToDate: Strings.Finance.ytd
        case .year: Strings.Finance.n1Y
        case .threeYears: Strings.Finance.n3Y
        case .fiveYears: Strings.Finance.n5Y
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
