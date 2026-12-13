import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Backups, imports, and deletion.
struct DataManagementView: View {
    @Environment(\.modelContext) private var context
    @StateObject private var viewModel = DataImportViewModel()
    @EnvironmentObject private var workouts: WorkoutStore
    @State private var importingBackup = false
    @State private var exportingBackup = false
    @State private var backupDocument = BackupDocument()
    @State private var exportFilename = "Lifify"
    @State private var destructiveAction: DestructiveAction?
    @State private var resetError: String?
    @AppStorage("appLanguage") private var language = "de"
    @AppStorage("appTheme") private var theme = AppTheme.system.rawValue
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @AppStorage("onboardingInProgress") private var onboardingInProgress = false
    @AppStorage("userName") private var userName = ""
    @AppStorage("dashboardPeriodMode") private var dashboardPeriod = DashboardPeriodMode.calendarMonth.rawValue
    @AppStorage("onboardingStep") private var onboardingStep = 0
    @AppStorage(TradeFeePreference.storageKey) private var defaultTradeFeeCents = TradeFeePreference.defaultCents
    @AppStorage(TradeAccountPreference.storageKey) private var defaultCheckingAccountID = ""

    var body: some View {
        AppForm {
            Section {
                Button {
                    createBackup(.all)
                } label: {
                    Label(L("Gesamte App exportieren", "Export entire app"), systemImage: "square.and.arrow.up")
                }
                Button {
                    createBackup(.finance)
                } label: {
                    Label(L("Finanzen exportieren", "Export finance"), systemImage: "eurosign.circle")
                }
                Button {
                    createBackup(.challenges)
                } label: {
                    Label(L("Challenges exportieren", "Export challenges"), systemImage: "trophy.circle")
                }
                Button {
                    createBackup(.training)
                } label: {
                    Label(L("Gesundheit exportieren", "Export health"), systemImage: "heart.circle")
                }
                Button {
                    importingBackup = true
                } label: {
                    Label(L("Sicherung wiederherstellen", "Restore backup"), systemImage: "arrow.clockwise.icloud")
                }
            } header: {
                InfoHeader(L("Sicherung", "Backup"), info: L(
                    "Exportieren legt eine JSON-Datei an, die du in der Dateien-App, in iCloud Drive oder per AirDrop ablegen kannst. „Gesamte App“ enthält alles; Finanzen, Challenges (mit Kalender, Shop und Coins) und Gesundheit (Training und Mahlzeiten) sichern nur ihren Bereich. Beim Wiederherstellen ersetzt eine Teilsicherung nur ihren Bereich, eine volle Sicherung ersetzt alles. Fotos und der Gemini-Schlüssel sind nicht enthalten.",
                    "Export creates a JSON file you can keep in the Files app, iCloud Drive, or send by AirDrop. \"Entire app\" holds everything; finance, challenges (with calendar, shop, and coins), and health (training and meals) save only their area. On restore, a partial backup replaces only its area; a full backup replaces everything. Photos and the Gemini key are not included."
                ))
            }
            .appGlassRow()

            Section {
                NavigationLink {
                    AutoBackupSettingsView()
                } label: {
                    SettingsCategoryLabel(title: L("Automatische Sicherung", "Automatic backup"), systemImage: "clock.arrow.circlepath",
                                          value: AutoBackup.shortStatus())
                }
            }
            .appGlassRow()

            Section {
                Button(role: .destructive) {
                    destructiveAction = .deleteFinance
                } label: {
                    Label(L("Finanzen löschen", "Delete finance"), systemImage: "eurosign.circle")
                }
                Button(role: .destructive) {
                    destructiveAction = .deleteHealth
                } label: {
                    Label(L("Gesundheit löschen", "Delete health"), systemImage: "heart.circle")
                }
                Button(role: .destructive) {
                    destructiveAction = .deleteChallenges
                } label: {
                    Label(L("Challenges löschen", "Delete challenges"), systemImage: "trophy.circle")
                }
                Button(role: .destructive) {
                    destructiveAction = .deleteData
                } label: {
                    Label(L("Alle Daten löschen", "Delete all data"), systemImage: "trash")
                }
                Button(role: .destructive) {
                    destructiveAction = .resetApp
                } label: {
                    Label(L("App zurücksetzen", "Reset app"), systemImage: "arrow.counterclockwise")
                }
            } header: {
                InfoHeader(L("Zurücksetzen", "Reset"), info: L(
                    "Löschen entfernt die Daten eines Bereichs endgültig; vorher fragt Lifify noch einmal nach. „Alle Daten löschen“ leert die Inhalte aller Bereiche, behält aber Konten, Sprache und Erscheinungsbild. „App zurücksetzen“ löscht auch Konten, Trainingsdaten und Einstellungen und startet die Einrichtung neu. Sichere vorher, wenn du etwas behalten willst.",
                    "Delete removes an area's data for good; Lifify asks once more first. \"Delete all data\" empties the content of every area but keeps accounts, language, and appearance. \"Reset app\" also deletes accounts, workout data, and settings and starts setup again. Back up first if you want to keep anything."
                ))
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(L("Daten", "Data"))
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            destructiveAction?.title ?? "",
            isPresented: Binding(
                get: { destructiveAction != nil },
                set: { if !$0 { destructiveAction = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(L("Abbrechen", "Cancel"), role: .cancel) {}
            Button(L("Endgültig löschen", "Delete permanently"), role: .destructive) {
                runDestructiveAction()
            }
        } message: {
            Text(destructiveAction?.message ?? "")
        }
        .alert(L("Zurücksetzen fehlgeschlagen", "Reset failed"), isPresented: Binding(
            get: { resetError != nil },
            set: { if !$0 { resetError = nil } }
        )) {
            Button("OK") { resetError = nil }
        } message: {
            Text(resetError ?? "")
        }
        .fileImporter(
            isPresented: $importingBackup,
            allowedContentTypes: [.json],
            allowsMultipleSelection: BackupScope.allowsSeveralFiles
        ) { result in
            if case let .success(urls) = result, !urls.isEmpty {
                viewModel.restoreBackups(from: urls, context: context)
            } else if case let .failure(error) = result {
                viewModel.message = error.localizedDescription
            }
        }
        .fileExporter(
            isPresented: $exportingBackup,
            document: backupDocument,
            contentType: .json,
            defaultFilename: exportFilename
        ) { result in
            if case let .failure(error) = result { viewModel.message = error.localizedDescription }
        }
        .alert(L("Lifify", "Lifify"), isPresented: Binding(
            get: { viewModel.message != nil && viewModel.review == nil },
            set: { if !$0 { viewModel.message = nil } }
        )) {
            Button("OK") { viewModel.message = nil }
        } message: {
            Text(viewModel.message ?? "")
        }
    }

    /// Reads the data only when a backup is made, so this screen stays light, and opens the exporter.
    private func createBackup(_ scope: BackupScope) {
        do {
            backupDocument = BackupDocument(data: try BackupService.exportAll(
                context: context,
                scope: scope,
                workoutSnapshot: try workouts.exportSnapshotData()
            ))
            exportFilename = "\(scope.exportFilenamePrefix)-\(Date.now.dayKey)"
            exportingBackup = true
        } catch {
            viewModel.message = error.localizedDescription
        }
    }

    /// Runs the confirmed deletion.
    private func runDestructiveAction() {
        do {
            switch destructiveAction {
            case .deleteData:
                try BackupService.deleteUserData(from: context)
            case .deleteFinance:
                try BackupService.deleteFinanceData(from: context)
            case .deleteHealth:
                try BackupService.deleteHealthData(from: context)
                workouts.reset()
            case .deleteChallenges:
                try BackupService.deleteChallengeData(from: context)
            case .resetApp:
                try BackupService.resetApp(from: context)
                workouts.reset()
                ExerciseImageStore.removeAll()
                defaultTradeFeeCents = TradeFeePreference.defaultCents
                defaultCheckingAccountID = ""
                language = "de"
                theme = AppTheme.system.rawValue
                userName = ""
                dashboardPeriod = DashboardPeriodMode.calendarMonth.rawValue
                onboardingStep = 0
                onboardingInProgress = false
                hasCompletedOnboarding = false
            case nil:
                break
            }
            destructiveAction = nil
        } catch {
            resetError = error.localizedDescription
        }
    }

}

/// The bank import section.
struct FinanceImportSettings: View {
    @ObservedObject var viewModel: DataImportViewModel
    @Binding var importingBank: Bool
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.name) private var accounts: [Account]
    @Query private var entries: [LedgerEntry]

    var body: some View {
        Section {
            Picker(L("Zielkonto", "Destination account"), selection: $viewModel.destination) {
                Text(L("Auswählen", "Select")).tag(Optional<BankImportDestination>.none)
                Text(L("Neues separates Girokonto", "New separate checking account")).tag(Optional(BankImportDestination.separateChecking))
                ForEach(accounts.filter { $0.kind != .portfolio && $0.kind != .savingsGroup }) { account in
                    Text(account.name).tag(Optional(BankImportDestination.account(account.id)))
                }
            }
            Button {
                importingBank = true
            } label: {
                Label(L("CSV oder CAMT importieren", "Import CSV or CAMT"), systemImage: "square.and.arrow.down")
            }
            if viewModel.pendingBank != nil {
                Text(L(
                    "Wie hoch ist der aktuelle Kontostand auf diesem Konto?",
                    "What is the current balance on this account?"
                ))
                .font(.headline)
                TextField(L("Aktueller Kontostand", "Current balance"), text: $viewModel.currentBalanceText)
                    .keyboardType(.decimalPad)
                Button(L("Import abschließen", "Finish import")) {
                    viewModel.commitPendingBank(context: context, existingEntries: entries)
                }
                .disabled(Money.cents(from: viewModel.currentBalanceText) == nil)
                Button(L("Abbrechen", "Cancel"), role: .cancel) {
                    viewModel.cancelPendingBank()
                }
            }
        } header: {
            InfoHeader(L("Bankimport", "Bank import"), info: L(
                "Lade die Umsätze im Online-Banking als CSV oder CAMT-Datei herunter, wähle das Zielkonto und öffne die Datei hier; auch PayPal-Aktivitäten als CSV gehen. Tage, die schon importiert sind, überspringt Lifify; ähnliche Buchungen zeigt es dir vor dem Übernehmen zur Prüfung. Zum Schluss gibst du den heutigen Kontostand an, damit der Saldo stimmt.",
                "Download your transactions from online banking as a CSV or CAMT file, pick the destination account, and open the file here; PayPal activity as CSV works too. Days already imported are skipped; similar bookings are shown for a check before they are taken over. At the end you enter today's balance so the account matches."
            ))
        }
        .appGlassRow()
        .fileImporter(
            isPresented: $importingBank,
            allowedContentTypes: [.commaSeparatedText, .xml, .plainText],
            allowsMultipleSelection: false
        ) { result in
            if case let .success(urls) = result, let url = urls.first {
                viewModel.importBankFile(from: url, context: context, existingEntries: entries)
            } else if case let .failure(error) = result {
                viewModel.message = error.localizedDescription
            }
        }
    }
}

/// The deletions that need confirmation.
enum DestructiveAction {
    case deleteFinance
    case deleteHealth
    case deleteChallenges
    case deleteData
    case resetApp

    var title: String {
        switch self {
        case .deleteFinance: L("Finanzen löschen?", "Delete finance?")
        case .deleteHealth: L("Gesundheit löschen?", "Delete health?")
        case .deleteChallenges: L("Challenges löschen?", "Delete challenges?")
        case .deleteData: L("Alle Daten löschen?", "Delete all data?")
        case .resetApp: L("App vollständig zurücksetzen?", "Reset the entire app?")
        }
    }

    var message: String {
        switch self {
        case .deleteFinance:
            L(
                "Buchungen, Budgets, Prognosen, Einkäufe, Schulden, Depot und Pools werden gelöscht. Konten, Challenges, Kalender und Trainings bleiben.",
                "Transactions, budgets, forecasts, shopping, debts, holdings, and pools will be deleted. Accounts, challenges, calendar, and training remain."
            )
        case .deleteHealth:
            L(
                "Trainingspläne, Einheiten, Mahlzeiten mit Fotos und die Verknüpfungen zu Challenges werden gelöscht. Fast-Food-Käufe dieser Mahlzeiten werden erstattet. Challenges, Kalender und Finanzen bleiben.",
                "Workout plans, sessions, meals with photos, and the links to challenges will be deleted. Fast-food purchases of those meals are refunded. Challenges, calendar, and finance remain."
            )
        case .deleteChallenges:
            L(
                "Challenges, Kalender, Shop, Coins und die Verknüpfungen zu Trainings werden gelöscht. Streak-Multiplikatoren, der Freeze-Faktor und die Abstinenz-Boni gehen auf die Standardwerte zurück. Trainingspläne und Finanzen bleiben.",
                "Challenges, calendar, shop, coins, and the links to workouts will be deleted. Streak multipliers, the freeze factor, and the abstinence bonuses return to their defaults. Workout plans and finance remain."
            )
        case .deleteData:
            L(
                "Buchungen, Budgets, Challenges und weitere Inhalte werden gelöscht. Streak-Multiplikatoren, der Freeze-Faktor und die Abstinenz-Boni gehen auf die Standardwerte zurück. Konten, Sprache und Erscheinungsbild bleiben.",
                "Transactions, budgets, challenges, and other content will be deleted. Streak multipliers, the freeze factor, and the abstinence bonuses return to their defaults. Accounts, language, and appearance remain."
            )
        case .resetApp:
            L(
                "Auch Konten, Trainingsdaten und Einstellungen werden gelöscht. Danach beginnt die Ersteinrichtung erneut.",
                "Accounts, workout data, and settings will also be deleted. Initial setup starts again afterward."
            )
        }
    }
}
