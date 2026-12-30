import LififyCore
import LififyHealth
import LififyFinance
import LififyHealth
import SwiftData
import SwiftUI

/// Connects Lifify with Ultron.
///
/// Before the code and the folder are set the page shows only these two steps. Once connected it shows
/// the status, the notices, whether Ultron may enter things, and what Ultron sees; code, folder, and
/// disconnecting sit on the "Connection" page.
struct UltronSettingsView: View {
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var workouts: WorkoutStore
    @Environment(FinanceLock.self) private var lock
    @AppStorage(FinanceLockSettings.enabledKey) private var isLockEnabled = true

    // Mirrors of the stored settings; `reload` reads them again after each change.
    @State private var needsSetup = true
    @State private var folderName: String?
    @State private var areas: Set<UltronAreaName> = []
    @State private var allowsWriting = false
    @State private var lastWritten: Date?
    @State private var lastError: String?
    @State private var unreadable = 0
    @State private var notices: [UltronNotice] = []
    @State private var message: String?

    var body: some View {
        AppForm {
            if needsSetup {
                UltronCodeSection(title: Strings.General.ultronStepCode, onChange: reload)
                UltronFolderSection(title: Strings.General.ultronStepFolder, onChange: reload)
            } else {
                statusSection
                noticeSection
                writingSection
                areaSections
                connectionSection
            }
        }
        .navigationTitle(Strings.General.ultronSettingsTitle)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: reload)
        // Ultron's entries arrive after the Yummai sync, possibly while this page is already open.
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification).receive(on: DispatchQueue.main)) { _ in
            notices = UltronNoticeStore.pending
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

    private var areaSections: some View {
        ForEach(UltronAreaGroup.allCases, id: \.self) { group in
            Section {
                ForEach(group.areas, id: \.self) { area in
                    Toggle(area.title, isOn: Binding(
                        get: { areas.contains(area) },
                        set: { enabled in
                            UltronSettings.set(area, enabled: enabled)
                            apply()
                        }
                    ))
                }
                if !areas.isDisjoint(with: group.areas) {
                    Button(Strings.General.ultronAllOff) {
                        UltronSettings.switchOff(group)
                        apply()
                    }
                }
            } header: {
                if group == .finance {
                    InfoHeader("\(Strings.General.ultronAreas) · \(group.title)", info: Strings.General.ultronAreasInfo)
                } else {
                    Text(group.title)
                }
            } footer: {
                // With every switch off Lifify writes nothing; the page says so without opening the info.
                if group == .health && areas.isEmpty {
                    Label(Strings.General.ultronAreasInfo, systemImage: "exclamationmark.circle")
                }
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
            Label(Strings.General.ultronConnected, systemImage: "checkmark.circle.fill")
                .appAccentForeground()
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
        } header: {
            InfoHeader(Strings.General.ultronStatus, info: Strings.General.ultronStatusInfo)
        }
    }

    private var connectionSection: some View {
        Section {
            NavigationLink {
                UltronConnectionView()
            } label: {
                SettingsCategoryLabel(title: Strings.General.ultronConnection, systemImage: "link",
                                      value: folderName ?? "")
            }
        }
    }

    private func reload() {
        needsSetup = UltronSettings.needsSetup
        folderName = UltronFolder.name
        areas = UltronSettings.enabledAreas
        allowsWriting = UltronSettings.allowsWriting
        lastWritten = UltronSettings.lastWritten
        lastError = UltronSettings.lastError
        unreadable = UltronSettings.unreadableEntries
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
}

private extension UltronAreaGroup {
    /// The name of the group above its switches.
    var title: String {
        switch self {
        case .finance: Strings.General.finance
        case .challenges: Strings.General.challenges
        case .health: Strings.General.health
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
