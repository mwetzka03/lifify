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
                    Label(Strings.General.exportEntireApp, systemImage: "square.and.arrow.up")
                }
                Button {
                    createBackup(.finance)
                } label: {
                    Label(Strings.General.exportFinance, systemImage: "eurosign.circle")
                }
                Button {
                    createBackup(.challenges)
                } label: {
                    Label(Strings.General.exportChallenges, systemImage: "trophy.circle")
                }
                Button {
                    createBackup(.training)
                } label: {
                    Label(Strings.General.exportHealth, systemImage: "heart.circle")
                }
                Button {
                    importingBackup = true
                } label: {
                    Label(Strings.General.restoreBackup, systemImage: "arrow.clockwise.icloud")
                }
            } header: {
                InfoHeader(Strings.General.backup, info: Strings.General.exportCreatesAJsonFileYou)
            }
            .appGlassRow()

            Section {
                NavigationLink {
                    AutoBackupSettingsView()
                } label: {
                    SettingsCategoryLabel(title: Strings.General.automaticBackup, systemImage: "clock.arrow.circlepath",
                                          value: AutoBackup.shortStatus())
                }
                NavigationLink {
                    UltronSettingsView()
                } label: {
                    SettingsCategoryLabel(title: Strings.General.ultronSettingsTitle, systemImage: "antenna.radiowaves.left.and.right")
                }
            }
            .appGlassRow()

            Section {
                Button(role: .destructive) {
                    destructiveAction = .deleteFinance
                } label: {
                    Label(Strings.General.deleteFinance, systemImage: "eurosign.circle")
                }
                Button(role: .destructive) {
                    destructiveAction = .deleteHealth
                } label: {
                    Label(Strings.General.deleteHealth, systemImage: "heart.circle")
                }
                Button(role: .destructive) {
                    destructiveAction = .deleteChallenges
                } label: {
                    Label(Strings.General.deleteChallenges, systemImage: "trophy.circle")
                }
                Button(role: .destructive) {
                    destructiveAction = .deleteData
                } label: {
                    Label(Strings.General.deleteAllData, systemImage: "trash")
                }
                Button(role: .destructive) {
                    destructiveAction = .resetApp
                } label: {
                    Label(Strings.General.resetApp, systemImage: "arrow.counterclockwise")
                }
            } header: {
                InfoHeader(Strings.General.reset, info: Strings.General.deleteRemovesAnAreaSData)
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(Strings.General.data)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            destructiveAction?.title ?? "",
            isPresented: Binding(
                get: { destructiveAction != nil },
                set: { if !$0 { destructiveAction = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(Strings.General.cancel, role: .cancel) {}
            Button(Strings.General.deletePermanently, role: .destructive) {
                runDestructiveAction()
            }
        } message: {
            Text(destructiveAction?.message ?? "")
        }
        .alert(Strings.General.resetFailed, isPresented: Binding(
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
        .alert(Strings.General.lifify, isPresented: Binding(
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
            Picker(Strings.General.destinationAccount, selection: $viewModel.destination) {
                Text(Strings.General.select).tag(Optional<BankImportDestination>.none)
                Text(Strings.General.newSeparateCheckingAccount).tag(Optional(BankImportDestination.separateChecking))
                ForEach(accounts.filter { $0.kind != .portfolio && $0.kind != .savingsGroup }) { account in
                    Text(account.name).tag(Optional(BankImportDestination.account(account.id)))
                }
            }
            Button {
                importingBank = true
            } label: {
                Label(Strings.General.importCsvOrCamt, systemImage: "square.and.arrow.down")
            }
            if viewModel.pendingBank != nil {
                Text(Strings.General.whatIsTheCurrentBalanceOn)
                .font(.headline)
                TextField(Strings.General.currentBalance, text: $viewModel.currentBalanceText)
                    .keyboardType(.decimalPad)
                Button(Strings.General.finishImport) {
                    viewModel.commitPendingBank(context: context, existingEntries: entries)
                }
                .disabled(Money.cents(from: viewModel.currentBalanceText) == nil)
                Button(Strings.General.cancel, role: .cancel) {
                    viewModel.cancelPendingBank()
                }
            }
        } header: {
            InfoHeader(Strings.General.bankImport, info: Strings.General.downloadYourTransactionsFromOnlineBanking)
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
        case .deleteFinance: Strings.General.deleteFinance2
        case .deleteHealth: Strings.General.deleteHealth2
        case .deleteChallenges: Strings.General.deleteChallenges2
        case .deleteData: Strings.General.deleteAllData2
        case .resetApp: Strings.General.resetTheEntireApp
        }
    }

    var message: String {
        switch self {
        case .deleteFinance:
            Strings.General.transactionsBudgetsForecastsShoppingDebtsHoldings
        case .deleteHealth:
            Strings.General.workoutPlansSessionsMealsWithPhotos
        case .deleteChallenges:
            Strings.General.challengesCalendarShopCoinsAndThe
        case .deleteData:
            Strings.General.transactionsBudgetsChallengesAndOtherContent
        case .resetApp:
            Strings.General.accountsWorkoutDataAndSettingsWill
        }
    }
}
