import LififyCore
import LififyFinance
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// The holdings data of every fund: where it comes from, a refresh, and a manual import per fund.
/// It moved here from the depot's deep analysis, which stays a view without management.
struct FundDataSettingsView: View {
    @Query(sort: \PortfolioHolding.name) private var holdings: [PortfolioHolding]
    @State private var isLoading = false
    @State private var message: String?
    @State private var importTarget: PortfolioHolding?
    @State private var showsImporter = false
    /// Bumped after a change, so the rows read the stored data again.
    @State private var revision = 0

    var body: some View {
        let _ = revision
        AppForm {
            Section {
                ForEach(funds) { fundRow($0) }
                Button(isLoading ? L("Wird geladen", "Loading") : L("Zusammensetzungen aktualisieren", "Refresh holdings")) {
                    Task { await refresh() }
                }
                .disabled(isLoading || funds.isEmpty)
            } header: {
                InfoHeader(L("Fonds", "Funds"), info: L(
                    "Für die Tiefenanalyse (Firmen, Länder, Sektoren, Überschneidung) braucht Lifify die Zusammensetzung jedes Fonds. Sie kommt von Xtrackers, VanEck oder iShares; ein Index-ETF eines anderen Anbieters nutzt die Gewichte eines Fonds auf denselben Index. Lifify lädt sie automatisch höchstens einmal pro Woche, sobald du die Tiefenanalyse öffnest, oder sofort mit „Zusammensetzungen aktualisieren“. Eine eigene CSV- oder Excel-Datei an einem Fonds hat Vorrang.",
                    "The deep analysis (companies, countries, sectors, overlap) needs each fund's holdings. They come from Xtrackers, VanEck, or iShares; an index ETF of another issuer uses the weights of a fund on the same index. Lifify loads them automatically at most once a week when you open the deep analysis, or at once with \"Refresh holdings\". Your own CSV or Excel file at a fund takes priority."
                ))
            }
        }
        .navigationTitle(L("ETF-Daten", "ETF data"))
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $showsImporter, allowedContentTypes: Self.importTypes) { importHoldings($0) }
        .alert(L("Zusammensetzung", "Holdings"), isPresented: Binding(
            get: { message != nil },
            set: { if !$0 { message = nil } }
        )) {
            Button("OK") { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    /// The positions treated as funds.
    private var funds: [PortfolioHolding] {
        holdings.filter(FundDetection.isFund)
    }

    /// The file types of a manual holdings import.
    private static var importTypes: [UTType] {
        [.commaSeparatedText, .plainText] + [UTType(filenameExtension: "xlsx")].compactMap { $0 }
    }

    /// One fund with its data date and import action.
    private func fundRow(_ holding: PortfolioHolding) -> some View {
        let composition = FundCompositionStore.composition(isin: holding.symbol, name: holding.name)
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(holding.name)
                Text(status(composition))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Menu {
                Button(L("Datei importieren", "Import file"), systemImage: "square.and.arrow.down") {
                    importTarget = holding
                    showsImporter = true
                }
                if composition?.isManual == true {
                    Button(L("Eigene Datei entfernen", "Remove own file"), systemImage: "trash", role: .destructive) {
                        FundCompositionStore.removeManual(isin: holding.symbol)
                        revision += 1
                    }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .appAccentTint()
        }
    }

    /// Where a fund's data comes from, and whether it carries countries and sectors.
    private func status(_ composition: FundComposition?) -> String {
        guard let composition else { return L("Keine Daten, bitte Datei importieren", "No data, please import a file") }
        let source = composition.isManual ? L("Eigene Datei", "Own file") : L("Stand", "As of")
        let hasColumns = composition.constituents.contains { $0.country != nil }
        let columns = hasColumns ? "" : L(" · ohne Länder und Sektoren", " · without countries and sectors")
        return "\(source) \(AppDate.numeric(composition.fetchedAt))\(columns)"
    }

    /// Loads every fund's holdings again, and the profiles of single stocks.
    private func refresh() async {
        isLoading = true
        let failed = await FundCompositionLoader.refresh(funds: funds.map { (isin: $0.symbol, name: $0.name) }, force: true)
        let fundISINs = Set(funds.map(\.symbol))
        await SecurityProfileStore.loadMissing(isins: holdings.map(\.symbol).filter { !fundISINs.contains($0) })
        isLoading = false
        revision += 1
        if failed > 0 {
            message = L("\(failed) Quellen konnten nicht geladen werden.", "\(failed) sources could not be loaded.")
        }
    }

    /// Reads a chosen holdings file for the selected fund.
    private func importHoldings(_ result: Result<URL, Error>) {
        guard let target = importTarget, case .success(let url) = result else { return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let items = try FundCompositionParser.parse(Data(contentsOf: url), fileExtension: url.pathExtension)
            FundCompositionStore.storeManual(FundComposition(constituents: items, fetchedAt: .now, isManual: true), isin: target.symbol)
            revision += 1
        } catch {
            message = L("In dieser Datei wurde keine Bestandsliste gefunden.", "No holdings list was found in this file.")
        }
    }
}
