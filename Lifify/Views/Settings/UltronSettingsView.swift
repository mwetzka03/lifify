import LififyCore
import LififyFinance
import LififyHealth
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Connects Lifify with Ultron (code, folder, areas, writing, state) and stores the Yummai key.
struct UltronSettingsView: View {
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var workouts: WorkoutStore
    @Environment(FinanceLock.self) private var lock
    @AppStorage(FinanceLockSettings.enabledKey) private var isLockEnabled = true

    // Mirrors of the stored settings; `reload` reads them again after each change.
    @State private var hasCode = false
    @State private var folderName: String?
    @State private var areas: Set<UltronAreaName> = []
    @State private var allowsWriting = false
    @State private var lastWritten: Date?
    @State private var lastError: String?
    @State private var unreadable = 0
    @State private var hasYummaiKey = false
    @State private var notices: [UltronNotice] = []

    @State private var typedCode = ""
    @State private var codeInvalid = false
    @State private var typedYummaiKey = ""
    @State private var choosingFolder = false
    @State private var confirmingDisconnect = false
    @State private var message: String?

    var body: some View {
        AppForm {
            noticeSection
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
        // Ultron's entries arrive after the Yummai sync, possibly while this page is already open.
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification).receive(on: DispatchQueue.main)) { _ in
            notices = UltronNoticeStore.pending
        }
        .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
            choose(result)
        }
        .alert(Strings.General.lifify, isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    @ViewBuilder
    private var noticeSection: some View {
        if !notices.isEmpty {
            Section(UltronNoticeStore.title) {
                ForEach(notices.reversed()) { notice in
                    noticeRow(notice)
                }
            }
        }
    }

    private func noticeRow(_ notice: UltronNotice) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(notice.text(locked: isLockEnabled && !lock.isUnlocked))
                Text(notice.created.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if notice.undo != nil {
                    Button(Strings.General.ultronUndo) { undo(notice) }
                        .buttonStyle(.borderless)
                }
            }
            Spacer()
            Button {
                UltronNoticeStore.dismiss(notice.id)
                reload()
            } label: {
                Image(systemName: "xmark")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Strings.General.closeNotice)
        }
    }

    private var codeSection: some View {
        Section {
            if hasCode {
                Text(Strings.General.ultronCodeStored)
                    .foregroundStyle(.secondary)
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
            if hasCode || folderName != nil {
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
        hasCode = UltronSettings.code != nil
        folderName = UltronFolder.name
        areas = UltronSettings.enabledAreas
        allowsWriting = UltronSettings.allowsWriting
        lastWritten = UltronSettings.lastWritten
        lastError = UltronSettings.lastError
        unreadable = UltronSettings.unreadableEntries
        hasYummaiKey = YummaiKey.isStored
        notices = UltronNoticeStore.pending
    }

    /// Deletes what Ultron entered and writes the new state for it.
    private func undo(_ notice: UltronNotice) {
        if !UltronNoticeStore.undo(notice.id, context: context) {
            message = Strings.General.ultronUndoFailed
        }
        apply()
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
