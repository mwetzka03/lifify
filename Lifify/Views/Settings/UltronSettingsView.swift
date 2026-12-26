import LififyCore
import LififyHealth
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Connects Lifify with Ultron (code, folder, areas, writing, state) and stores the Yummai key.
struct UltronSettingsView: View {
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var workouts: WorkoutStore

    // Mirrors of the stored settings; `reload` reads them again after each change.
    @State private var code: String?
    @State private var folderName: String?
    @State private var areas: Set<UltronAreaName> = []
    @State private var allowsWriting = false
    @State private var lastWritten: Date?
    @State private var lastError: String?
    @State private var unreadable = 0
    @State private var hasYummaiKey = false

    @State private var typedCode = ""
    @State private var codeInvalid = false
    @State private var typedYummaiKey = ""
    @State private var choosingFolder = false
    @State private var confirmingDisconnect = false
    @State private var message: String?

    var body: some View {
        AppForm {
            codeSection
            folderSection
            areaSection
            writingSection
            statusSection
            yummaiSection
        }
        .navigationTitle(Strings.General.ultronSettingsTitle)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: reload)
        .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
            choose(result)
        }
        .alert(Strings.General.lifify, isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    private var codeSection: some View {
        Section {
            if let code {
                Text(code)
                    .font(.body.monospaced())
                    .privacySensitive()
            }
            TextField(Strings.General.ultronCode, text: $typedCode)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .onChange(of: typedCode) { codeInvalid = false }
                .onSubmit(saveCode)
            if codeInvalid {
                Label(Strings.General.ultronCodeInvalid, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }
            Button(Strings.General.save, action: saveCode)
                .disabled(typedCode.trimmingCharacters(in: .whitespaces).isEmpty)
        } header: {
            InfoHeader(Strings.General.ultronCode, info: Strings.General.ultronCodeInfo)
        }
    }

    private var folderSection: some View {
        Section {
            Button {
                choosingFolder = true
            } label: {
                Label(folderName.map { Strings.General.folder($0) } ?? Strings.General.chooseFolder, systemImage: "folder")
            }
        } header: {
            InfoHeader(Strings.General.folder2, info: Strings.General.ultronFolderInfo)
        }
    }

    private var areaSection: some View {
        Section {
            ForEach(UltronAreaName.allCases, id: \.self) { area in
                Toggle(area.title, isOn: Binding(
                    get: { areas.contains(area) },
                    set: { enabled in
                        UltronSettings.set(area, enabled: enabled)
                        apply()
                    }
                ))
            }
        } header: {
            InfoHeader(Strings.General.ultronAreas, info: Strings.General.ultronAreasInfo)
        } footer: {
            // With every switch off Lifify writes nothing; the page says so without opening the info.
            if areas.isEmpty {
                Label(Strings.General.ultronAreasInfo, systemImage: "exclamationmark.circle")
            }
        }
    }

    private var writingSection: some View {
        Section {
            Toggle(Strings.General.ultronAllowsWriting, isOn: Binding(
                get: { allowsWriting },
                set: { allowed in
                    UltronSettings.allowsWriting = allowed
                    apply()
                }
            ))
            .infoAccessory(Strings.General.ultronAllowsWritingInfo)
        }
    }

    private var statusSection: some View {
        Section {
            Text(lastWritten.map { Strings.General.ultronLastWritten($0.formatted(date: .abbreviated, time: .shortened)) }
                ?? Strings.General.ultronNeverWritten)
                .foregroundStyle(.secondary)
            if let lastError {
                Label(Strings.General.ultronLastError(lastError), systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }
            if unreadable > 0 {
                Label(Strings.General.ultronUnreadable(String(unreadable)), systemImage: "questionmark.folder")
                    .foregroundStyle(.secondary)
            }
            if code != nil || folderName != nil {
                Button(role: .destructive) {
                    confirmingDisconnect = true
                } label: {
                    Label(Strings.General.ultronDisconnect, systemImage: "xmark.circle")
                }
                .confirmationDialog(Strings.General.ultronDisconnectQuestion, isPresented: $confirmingDisconnect, titleVisibility: .visible) {
                    Button(Strings.General.ultronDisconnect, role: .destructive) {
                        UltronSettings.disconnect()
                        typedCode = ""
                        reload()
                    }
                    Button(Strings.General.cancel, role: .cancel) {}
                } message: {
                    Text(Strings.General.ultronDisconnectMessage)
                }
            }
        } header: {
            InfoHeader(Strings.General.ultronStatus, info: Strings.General.ultronStatusInfo)
        }
    }

    private var yummaiSection: some View {
        Section {
            if hasYummaiKey {
                Text(Strings.General.yummaiKeyStored)
                    .foregroundStyle(.secondary)
            }
            SecureField(Strings.General.yummaiKey, text: $typedYummaiKey)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .onSubmit(saveYummaiKey)
            Button(Strings.General.save, action: saveYummaiKey)
                .disabled(typedYummaiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            if hasYummaiKey {
                Button(Strings.General.delete, role: .destructive) {
                    YummaiKey.clear()
                    reload()
                }
            }
        } header: {
            InfoHeader(Strings.General.yummaiKey, info: Strings.General.yummaiKeyInfo)
        }
    }

    private func reload() {
        code = UltronSettings.displayCode
        folderName = UltronFolder.name
        areas = UltronSettings.enabledAreas
        allowsWriting = UltronSettings.allowsWriting
        lastWritten = UltronSettings.lastWritten
        lastError = UltronSettings.lastError
        unreadable = UltronSettings.unreadableEntries
        hasYummaiKey = YummaiKey.isStored
    }

    /// Writes the state for Ultron at once, then reads the settings again.
    private func apply() {
        UltronWriter.writeAfterSettingsChange(context: context, workouts: workouts.sessions)
        reload()
    }

    private func saveCode() {
        guard UltronSettings.setCode(typedCode) else {
            codeInvalid = true
            return
        }
        typedCode = ""
        apply()
    }

    /// An empty field keeps the stored key; deleting has its own button.
    private func saveYummaiKey() {
        guard !typedYummaiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        YummaiKey.save(typedYummaiKey)
        typedYummaiKey = ""
        reload()
    }

    private func choose(_ result: Result<URL, Error>) {
        do {
            try UltronFolder.choose(result.get())
            apply()
        } catch {
            message = error.localizedDescription
        }
    }
}

private extension UltronAreaName {
    /// The name of the area on its switch.
    var title: String {
        switch self {
        case .bookings: Strings.General.ultronAreaBookings
        case .budgets: Strings.General.ultronAreaBudgets
        case .fixedCosts: Strings.General.ultronAreaFixedCosts
        case .expectedIncome: Strings.General.ultronAreaExpectedIncome
        case .accounts: Strings.General.ultronAreaAccounts
        case .portfolio: Strings.General.ultronAreaPortfolio
        case .shopping: Strings.General.ultronAreaShopping
        case .debts: Strings.General.ultronAreaDebts
        case .sharedExpenses: Strings.General.ultronAreaSharedExpenses
        case .challenges: Strings.General.ultronAreaChallenges
        case .challengeHistory: Strings.General.ultronAreaChallengeHistory
        case .coins: Strings.General.ultronAreaCoins
        case .workouts: Strings.General.ultronAreaWorkouts
        case .meals: Strings.General.ultronAreaMeals
        case .steps: Strings.General.ultronAreaSteps
        case .abstinence: Strings.General.ultronAreaAbstinence
        case .mood: Strings.General.ultronAreaMood
        case .body: Strings.General.ultronAreaBody
        }
    }
}
