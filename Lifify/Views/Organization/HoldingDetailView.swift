import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// Edits one lot.
private struct LotEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    let holding: PortfolioHolding
    let lot: HoldingLot
    var onFinish: (Bool) -> Void
    @State private var date: Date
    @State private var quantity: String
    @State private var amount: String
    @State private var kind: LotKind

    init(holding: PortfolioHolding, lot: HoldingLot, onFinish: @escaping (Bool) -> Void) {
        self.holding = holding
        self.lot = lot
        self.onFinish = onFinish
        _date = State(initialValue: lot.date)
        _quantity = State(initialValue: String(lot.quantity))
        _amount = State(initialValue: String(format: "%.2f", Double(abs(lot.amountCents)) / 100))
        if lot.isSale {
            _kind = State(initialValue: .sale)
        } else if lot.isSavingsPlan {
            _kind = State(initialValue: .savings)
        } else {
            _kind = State(initialValue: .buy)
        }
    }

    var body: some View {
        NavigationStack {
            AppForm {
                DatePicker(L("Datum", "Date"), selection: $date, displayedComponents: .date)
                TextField(L("Stückzahl", "Quantity"), text: $quantity)
                    .keyboardType(.decimalPad)
                TextField(L("Betrag", "Amount"), text: $amount)
                    .keyboardType(.decimalPad)
                Picker(L("Art", "Type"), selection: $kind) {
                    ForEach(LotKind.allCases) { Text($0.label).tag($0) }
                }
            }
            .appGlassList()
            .navigationTitle(L("Einzelposition", "Individual position"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Abbrechen", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Speichern", "Save")) { save() }
                }
            }
        }
    }

    /// Saves the lot and its booking.
    private func save() {
        let count = Double(quantity.replacingOccurrences(of: ",", with: ".")) ?? 0
        guard count > 0, let cents = Money.cents(from: amount), cents > 0 else { return }
        var updated = lot
        updated.date = date
        updated.quantity = count
        updated.unitPriceCents = Int((Double(cents) / count).rounded())
        updated.amountCents = kind == .sale ? cents : -cents
        updated.isSale = kind == .sale
        updated.isSavingsPlan = kind == .savings
        var lots = HoldingLotStore.lots(for: holding.id)
        if let index = lots.firstIndex(where: { $0.id == lot.id }) {
            lots[index] = updated
            HoldingLotStore.replace(lots, holdingID: holding.id)
        }
        HoldingMaintenance.updateLedger(previous: lot, updated: updated, holding: holding, context: context)
        let kept = HoldingMaintenance.sync(holding, context: context)
        onFinish(kept)
        dismiss()
    }
}

/// Whether a lot is a buy, sale, or savings plan.
private enum LotKind: String, CaseIterable, Identifiable {
    case buy, savings, sale
    var id: String { rawValue }
    var label: String {
        switch self {
        case .buy: L("Kauf", "Purchase")
        case .savings: L("Sparplan", "Savings plan")
        case .sale: L("Verkauf", "Sale")
        }
    }
}

/// Details of a position.
struct HoldingDetailView: View {
    let holding: PortfolioHolding
    /// The day the depot is valued on. Lots after it stay out; a future day adds the planned purchases.
    let day: Date
    /// The last day of the selected period. In the running period, planned buys up to it are
    /// listed as forecasts but not counted in the value.
    let listDay: Date
    let holdings: [PortfolioHolding]
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage("portfolioPerformanceBasis") private var basis = PortfolioBasis.today.rawValue
    @AppStorage("portfolioPerformanceUnit") private var unit = PortfolioUnit.percent.rawValue
    @State private var showingBuy = false
    @State private var showingSell = false
    @State private var lots: [HoldingLot] = []
    @State private var editedLot: HoldingLot?

    /// Whether the selected period is not the running one.
    private var timing: (isToday: Bool, isFuture: Bool) {
        let calendar = Calendar.current
        let target = calendar.startOfDay(for: day)
        let today = calendar.startOfDay(for: FinanceClock.now)
        return (target == today, target > today)
    }

    /// The lots held through the selected day.
    private var shownLots: [HoldingLot] {
        guard !timing.isToday else { return lots }
        let end = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: day)) ?? day
        return lots.filter { $0.date < end }
    }

    /// The forecast savings plan purchases until the end of the selected period.
    private var plannedPurchases: [PlannedPurchase] {
        let through = timing.isFuture ? day : listDay
        guard Calendar.current.startOfDay(for: through) > Calendar.current.startOfDay(for: FinanceClock.now) else { return [] }
        return HoldingMaintenance.plannedPurchases(of: holding, through: through, holdings: holdings)
    }

    var body: some View {
        let performance = projectedPerformance(holding, through: day, holdings: holdings)
        let selected = performance.selected(basis: basis, unit: unit)
        let quantity = HoldingMaintenance.quantity(of: holding, through: day, holdings: holdings)
        let value = timing.isToday ? performance.value : HoldingMaintenance.marketValue(of: holding, through: day, holdings: holdings)
        NavigationStack {
            AppForm {
                summarySection(value: value, quantity: quantity, selected: selected)
                if !shownLots.isEmpty || !plannedPurchases.isEmpty {
                    lotsSection(price: shownPriceCents(value: value, quantity: quantity))
                }
            }
            .appGlassList()
            .contentMargins(.top, 4, for: .scrollContent)
            .listSectionSpacing(10)
            .safeAreaInset(edge: .top, spacing: 0) { tradeButtons }
            .background { AppPlayfulCanvas() }
            .navigationTitle(holding.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarTitleDisplayMode(.inline)
            .onAppear(perform: reloadLots)
            .sheet(isPresented: $showingBuy, onDismiss: reloadLots) { HoldingTradeSheet(holding: holding, isSale: false) }
            .sheet(isPresented: $showingSell, onDismiss: reloadLots) { HoldingTradeSheet(holding: holding, isSale: true) }
            .sheet(item: $editedLot) { lot in
                LotEditor(holding: holding, lot: lot) { kept in
                    if kept {
                        reloadLots()
                    } else {
                        dismiss()
                    }
                }
            }
        }
    }

    /// Value and performance with their switches, then quantity, prices, ISIN, and the last update.
    ///
    /// - Parameters:
    ///   - value: The position's value on the shown day.
    ///   - quantity: The shares held on the shown day.
    ///   - selected: The performance in the chosen basis and unit.
    private func summarySection(value: Int, quantity: Double, selected: (text: String, cents: Int)) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 2) {
                if !timing.isToday {
                    Text("\(L("Stand", "As of")) \(AppDate.numeric(day))\(timing.isFuture ? " (\(L("Prognose", "forecast")))" : "")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(Money.string(cents: value))
                    .font(.title2.bold())
                Text(selected.text)
                    .font(.subheadline.bold())
                    .foregroundStyle(Self.gainColor(selected.cents))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            performancePickers
            LabeledContent(L("Stückzahl", "Quantity"), value: quantity.formatted())
            LabeledContent(
                timing.isFuture ? L("Kurs (Prognose)", "Price (forecast)") : L("Kurs", "Price"),
                value: Money.string(cents: shownPriceCents(value: value, quantity: quantity))
            )
            LabeledContent(L("Kaufkurs", "Purchase price"), value: Money.string(cents: holding.purchasePriceCents))
            if !holding.symbol.isEmpty {
                LabeledContent("ISIN", value: holding.symbol)
            }
            LabeledContent(
                L("Aktualisiert", "Updated"),
                value: "\(AppDate.numeric(holding.updatedAt)) \(AppDate.time(holding.updatedAt))"
            )
        }
        .appGlassRow()
    }

    /// The switches for the performance basis and unit.
    @ViewBuilder
    private var performancePickers: some View {
        Picker(L("Zeitraum", "Period"), selection: $basis) {
            ForEach(PortfolioBasis.allCases) { Text($0.label).tag($0.rawValue) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        Picker(L("Einheit", "Unit"), selection: $unit) {
            ForEach(PortfolioUnit.allCases) { Text($0.label).tag($0.rawValue) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    /// The lots held through the shown day and the planned purchases, each with its gain at a price.
    private func lotsSection(price: Int) -> some View {
        Section(L("Einzelpositionen", "Individual positions")) {
            ForEach(shownLots) { lot in
                lotRow(lot, price: price)
            }
            ForEach(Array(plannedPurchases.enumerated()), id: \.offset) { _, purchase in
                plannedRow(purchase, gain: HoldingLotGain.cents(of: purchase, priceCents: price))
            }
        }
        .appGlassRow()
    }

    /// A held lot; swiping edits or deletes it.
    private func lotRow(_ lot: HoldingLot, price: Int) -> some View {
        LotLine(
            title: lotTitle(lot),
            date: lot.date,
            detail: "\(lot.quantity.formatted()) × \(Money.string(cents: lot.unitPriceCents)) · \(Money.string(cents: abs(lot.amountCents)))",
            gain: lotGain(lot, priceCents: price),
            isForecast: false
        )
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                deleteLot(lot)
            } label: {
                Label(L("Löschen", "Delete"), systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button { editedLot = lot } label: {
                Label(L("Bearbeiten", "Edit"), systemImage: "pencil")
            }
            .appAccentTint()
        }
    }

    /// The buttons for buying more and selling.
    private var tradeButtons: some View {
        HStack(spacing: 12) {
            tradeIcon(L("Nachkauf", "Buy more"), systemImage: "plus.circle.fill") {
                showingBuy = true
            }
            tradeIcon(
                L("Verkaufen", "Sell"),
                systemImage: "minus.circle.fill",
                disabled: holding.quantity <= 0
            ) {
                showingSell = true
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 8)
    }

    /// Red for a loss, green for a gain, gray for none.
    static func gainColor(_ cents: Int) -> Color {
        cents < 0 ? .red : (cents > 0 ? .green : .secondary)
    }

    /// The price the details show: today's, or the forecast price of the selected day.
    private func shownPriceCents(value: Int, quantity: Double) -> Int {
        timing.isToday || quantity <= 0 ? holding.currentPriceCents : Int((Double(value) / quantity).rounded())
    }

    /// The gain of a bought lot at a price; cashback and gifts count their whole value.
    private func lotGain(_ lot: HoldingLot, priceCents: Int) -> Int? {
        HoldingLotGain.cents(of: lot, priceCents: priceCents)
    }

    /// A forecast savings plan purchase with its forecast gain. It cannot be edited because it has not happened.
    private func plannedRow(_ purchase: PlannedPurchase, gain: Int?) -> some View {
        LotLine(
            title: "\(L("Sparplan", "Savings plan")) (\(L("Prognose", "forecast")))",
            date: purchase.date,
            detail: "\(purchase.quantity.formatted(.number.precision(.fractionLength(0...4)))) × \(Money.string(cents: purchase.unitPriceCents)) · \(Money.string(cents: purchase.amountCents))",
            gain: gain,
            isForecast: true
        )
    }

    /// Deletes a lot and its booking.
    private func deleteLot(_ lot: HoldingLot) {
        HoldingMaintenance.deleteLedger(lot, holding: holding, context: context)
        HoldingLotStore.remove(lotID: lot.id, holdingID: holding.id)
        if HoldingMaintenance.sync(holding, context: context) {
            reloadLots()
        } else {
            dismiss()
        }
    }

    /// Reloads the lots.
    private func reloadLots() {
        lots = HoldingLotStore.lots(for: holding.id).sorted { $0.date < $1.date }
    }

    /// Describes a lot.
    private func lotTitle(_ lot: HoldingLot) -> String {
        if lot.isSale { return L("Verkauf", "Sale") }
        if lot.isSavingsPlan { return L("Sparplan", "Savings plan") }
        if lot.source == "cashback" { return "Cashback" }
        if lot.source == "gift" { return L("Depotgeschenk", "Portfolio gift") }
        if lot.source == "opening" { return L("Anfangsbestand", "Opening position") }
        return L("Kauf", "Purchase")
    }

    /// The icon of a trade.
    private func tradeIcon(
        _ title: String,
        systemImage: String,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 32, weight: .semibold))
                Text(title)
                    .font(.headline)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .liquidGlassSurface()
        }
        .buttonStyle(.borderless)
        .disabled(disabled)
        .accessibilityLabel(title)
    }
}

/// One lot line: title and date above, quantity times price and the gain below. A forecast is gray.
private struct LotLine: View {
    let title: String
    let date: Date
    let detail: String
    let gain: Int?
    let isForecast: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                    .foregroundStyle(isForecast ? Color.secondary : Color.primary)
                Spacer()
                Text(AppDate.numeric(date))
                    .foregroundStyle(.secondary)
            }
            HStack {
                Text(detail)
                    .foregroundStyle(.secondary)
                Spacer()
                if let gain {
                    Text(Money.signed(cents: gain))
                        .foregroundStyle(HoldingDetailView.gainColor(gain))
                }
            }
            .font(.caption)
        }
    }
}
