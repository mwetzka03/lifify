import LififyCore
import LififyHealth
import SwiftUI
import VisionKit

/// Scans a food barcode, loads its nutrients from Open Food Facts, and hands back a meal to check.
struct BarcodeScanView: View {
    @Environment(\.dismiss) private var dismiss
    let dayKey: String
    let onMeal: (MealRecord) -> Void
    @State private var code = ""
    @State private var food: BarcodeFood?
    @State private var grams = "100"
    @State private var loading = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            AppForm {
                if food == nil, BarcodeScanner.isReady {
                    Section {
                        BarcodeScanner { scanned in Task { await load(scanned) } }
                            .frame(height: 260)
                            .listRowInsets(EdgeInsets())
                    }
                }
                Section {
                    TextField(Strings.Health.enterBarcode, text: $code)
                        .keyboardType(.numberPad)
                        .onSubmit { Task { await load(code) } }
                    Button(Strings.Health.lookUp) { Task { await load(code) } }
                        .disabled(!BarcodeLookup.isBarcode(code) || loading)
                } footer: {
                    Text(message ?? Strings.Health.onlyTheBarcodeIsSentTo)
                }
                if let food { productSection(food) }
            }
            .navigationTitle(Strings.Health.barcode)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.General.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.Health.use) { use() }
                        .disabled(food == nil || amount == nil)
                }
            }
        }
    }

    /// The product with its calories per 100 g and the eaten amount.
    private func productSection(_ food: BarcodeFood) -> some View {
        Section {
            Text(food.name).font(.headline)
            LabeledContent(Strings.Health.per100G, value: "\(Int((food.per100g[Nutrient.calories.rawValue] ?? 0).rounded())) kcal")
            HStack {
                Text(Strings.General.amount)
                Spacer()
                TextField("100", text: $grams)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 80)
                Text("g").foregroundStyle(.secondary)
            }
        }
    }

    /// The eaten grams, or `nil` while the field is not a positive number.
    private var amount: Double? {
        Double(grams.replacingOccurrences(of: ",", with: ".")).flatMap { $0 > 0 ? $0 : nil }
    }

    /// Loads a product by its code.
    private func load(_ scanned: String) async {
        let trimmed = scanned.filter(\.isNumber)
        guard BarcodeLookup.isBarcode(trimmed), !loading, food?.barcode != trimmed else { return }
        code = trimmed
        loading = true
        message = Strings.Health.loading
        defer { loading = false }
        do {
            food = try await BarcodeLookup.food(barcode: trimmed)
            message = food == nil ? Strings.Health.openFoodFactsDoesNotKnow : nil
            if let serving = food?.servingGrams { grams = serving.formatted(.number.precision(.fractionLength(0...1))) }
        } catch {
            message = Strings.Health.openFoodFactsCannotBeReached
        }
    }

    /// Hands the meal to the editor, where it is checked and saved.
    private func use() {
        guard let food, let amount else { return }
        let meal = MealRecord(
            dayKey: dayKey,
            title: food.name,
            note: Strings.Health.openFoodFactsG(grams),
            source: .manual,
            status: .confirmed,
            nutrients: food.nutrients(grams: amount)
        )
        dismiss()
        onMeal(meal)
    }
}

/// The live camera barcode reader of VisionKit.
struct BarcodeScanner: UIViewControllerRepresentable {
    let onCode: (String) -> Void

    /// Whether the device can scan: a supported camera and the permission.
    @MainActor static var isReady: Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce, .code128])],
            qualityLevel: .balanced,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        try? scanner.startScanning()
        return scanner
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    /// Passes the first barcode the camera recognizes.
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void

        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            for item in addedItems {
                if case .barcode(let barcode) = item, let value = barcode.payloadStringValue {
                    onCode(value)
                    return
                }
            }
        }
    }
}
