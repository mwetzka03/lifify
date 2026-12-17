import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import PhotosUI
import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// The settings list.
struct SettingsView: View {
    @AppStorage("userName") private var userName = ""

    var body: some View {
        let rows = SettingsDirectory.rows()
        List {
            if let profile = rows.first(where: { $0.symbol == "person.fill" }) {
                Section {
                    NavigationLink {
                        UserSettingsView()
                    } label: {
                        profileRow(profile.title)
                    }
                }
                .appGlassRow()
            }
            Section {
                ForEach(rows.filter { $0.symbol != "person.fill" }) { row in
                    NavigationLink {
                        settingsDestination(row.symbol)
                    } label: {
                        SettingsCategoryLabel(title: row.title, systemImage: row.symbol)
                    }
                }
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(Strings.General.settings)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarTitleDisplayMode(.inline)
    }

    /// The profile row.
    private func profileRow(_ subtitle: String) -> some View {
        let trimmed = userName.trimmingCharacters(in: .whitespacesAndNewlines)
        return HStack(spacing: 14) {
            ProfileAvatar(side: 64)
            VStack(alignment: .leading, spacing: 2) {
                Text(trimmed.isEmpty ? Strings.General.name : trimmed)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 8)
    }
}

/// The screen of a settings entry.
@ViewBuilder
private func settingsDestination(_ symbol: String) -> some View {
    switch symbol {
    case "person.fill": UserSettingsView()
    case "eurosign": FinanceSettingsView()
    case AppSymbol.achievements: ChallengeSettingsView()
    case AppSymbol.health: HealthSettingsView()
    case "externaldrive.fill": DataManagementView()
    default: GeneralSettingsView()
    }
}

/// Texts of the developer mode.
enum DeveloperCopy {
    static var toggle: String { Strings.General.developerMode }
}

/// Appearance, then the app (notifications and version), then developer mode. The person lives under User.
enum GeneralSettingsOrder {
    static let sections = ["appearance", "app", "developer"]
}

/// Texts of the editors.
enum EditorCopy {
    static var moreSettings: String { Strings.General.moreSettings }
    static let moreStartsClosed = true
}

/// One settings entry: a symbol in a tinted circle, the title, and an optional value. Every link
/// to a settings page uses it, so all levels look like the first one.
struct SettingsCategoryLabel: View {
    @AppStyle private var style
    let title: String
    let systemImage: String
    var value: String?

    /// The row's symbol at the size of the others; an app asset is scaled to fit, since a font
    /// size only sizes system symbols.
    @ViewBuilder
    private var symbol: some View {
        if AppSymbol.assetName(in: systemImage) != nil {
            AppSymbol.image(systemImage)
                .resizable()
                .scaledToFit()
                .frame(width: 19, height: 19)
        } else {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
        }
    }

    var body: some View {
        let accent = style.accent
        HStack(spacing: 12) {
            symbol
                .foregroundStyle(accent)
                .frame(width: 34, height: 34)
                .background(accent.opacity(0.16), in: Circle())
            Text(title)
                .foregroundStyle(.primary)
            Spacer(minLength: 0)
            if let value {
                Text(value)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// General settings: appearance, a link to the notifications, developer mode, and the version.
private struct GeneralSettingsView: View {
    @Environment(\.modelContext) private var context
    @AppStorage("appLanguage") private var language = "de"
    @AppStorage("appTheme") private var theme = AppTheme.system.rawValue
    @AppStorage(AppPalette.storageKey) private var palette = AppPalette.green.rawValue
    @AppStorage(HomeCalendarMode.defaultKey) private var homeMode = HomeCalendarMode.fallback.rawValue
    @AppStorage(AppClock.modeKey) private var developerMode = false
    @AppStorage(TradeRepublicSample.revisionKey) private var tradeRepublicSampleRevision = 0
    @AppStorage(AppClock.dayKey) private var developerDay = 0.0
    @State private var confirmsWalletReset = false

    private var developerModeBinding: Binding<Bool> {
        Binding(
            get: { developerMode },
            set: { enabled in
                developerMode = enabled
                AppClock.resetSimulatedDay()
                SimulatedDayLedger.rollbackIfOnRealDay(context: context)
            }
        )
    }

    private var simulatedDay: Binding<Date> {
        Binding(
            get: {
                let _ = developerDay
                return AppClock.simulatedDay
            },
            set: {
                AppClock.setSimulatedDay($0)
                SimulatedDayLedger.rollbackIfOnRealDay(context: context)
            }
        )
    }

    var body: some View {
        AppForm {
            Section {
                Picker(Strings.General.language, selection: $language) {
                    Text("Deutsch").tag("de")
                    Text("English").tag("en")
                }
                Picker(Strings.General.appearance, selection: $theme) {
                    ForEach(AppTheme.allCases) { Text($0.label).tag($0.rawValue) }
                }
                Picker(Strings.General.style, selection: $palette) {
                    ForEach(AppPalette.allCases) { Text($0.label).tag($0.rawValue) }
                    Text(Strings.General.random).tag(AppPalette.randomRaw)
                }
                Picker(selection: $homeMode) {
                    ForEach(HomeCalendarMode.allCases) { Text($0.label).tag($0.rawValue) }
                } label: {
                    SettingLabel(title: Strings.General.homeStartView, detail: Strings.General.homeStartViewInfo)
                }
            } header: {
                InfoHeader(Strings.General.appearance2, info: Strings.General.languageSwitchesEveryTextOfThe)
            }
            .appGlassRow()
            Section {
                NavigationLink {
                    NotificationSettingsView()
                } label: {
                    SettingsCategoryLabel(title: Strings.General.notifications, systemImage: "bell.badge.fill")
                }
                LabeledContent(Strings.General.version, value: AppChrome.version)
            } header: {
                Text(Strings.General.app)
            }
            .appGlassRow()
            Section {
                Toggle(isOn: developerModeBinding) {
                    SettingLabel(title: DeveloperCopy.toggle, detail: Strings.General.forTryingThingsOutLififyActs)
                }
                if developerMode {
                    DatePicker(selection: simulatedDay, displayedComponents: .date) {
                        SettingLabel(title: Strings.General.currentDay, detail: Strings.General.thisDayAppliesToHomeChallenges)
                    }
                    let _ = tradeRepublicSampleRevision
                    NavigationLink {
                        TradeRepublicSampleView()
                    } label: {
                        SettingsCategoryLabel(title: TradeRepublicCopy.extract, systemImage: "doc.on.doc.fill")
                    }
                    Button(role: .destructive) {
                        confirmsWalletReset = true
                    } label: {
                        Label(Strings.General.clearWallet, systemImage: "trash")
                    }
                }
            } header: {
                Text(Strings.General.development)
            }
            .appGlassRow()
        }
        .confirmationDialog(
            Strings.General.clearTheWallet,
            isPresented: $confirmsWalletReset,
            titleVisibility: .visible
        ) {
            Button(Strings.General.deleteHistoryAndSetTo0, role: .destructive) {
                WalletReset.clear(context: context)
            }
        } message: {
            Text(Strings.General.allCoinBookingsAreDeletedFor)
        }
        .appGlassList()
        .navigationTitle(Strings.General.general)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The daily briefing per weekday and the evening wrap-up.
private struct NotificationSettingsView: View {
    @Environment(\.modelContext) private var context
    @AppStorage(LififyNotifications.briefingEnabledKey) private var briefingEnabled = true
    @AppStorage(LififyNotifications.briefingRevisionKey) private var briefingRevision = 0

    var body: some View {
        AppForm {
            Section {
                Toggle(Strings.General.dailyBriefing, isOn: $briefingEnabled)
                BriefingWeekBoard(
                    master: briefingEnabled,
                    revision: briefingRevision,
                    time: briefingBinding
                ) {
                    briefingRevision += 1
                }
            } header: {
                InfoHeader(Strings.General.morningBriefing, info: Strings.General.oneNoticeADayWithWhat)
            }
            .appGlassRow()
            EveningWrapUpSection()
            NoticeLimitsSection { Task { await replanNotices() } }
        }
        .onChange(of: briefingEnabled) { Task { await DailyBriefingService.refresh(context: context) } }
        .onChange(of: briefingRevision) { Task { await DailyBriefingService.refresh(context: context) } }
        .appGlassList()
        .navigationTitle(Strings.General.notifications)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Plans every pending notice again after the quiet hours or the hourly cap changed.
    private func replanNotices() async {
        await DailyBriefingService.refresh(context: context)
        await DailyBriefingService.scheduleFollowUps(context: context)
        await LififyNotifications.replan()
    }

    /// Binds a weekday's briefing time.
    private func briefingBinding(_ weekday: Int) -> Binding<Date> {
        Binding(
            get: {
                let _ = briefingRevision
                let clock = LififyNotifications.clock(for: weekday)
                var parts = Calendar.current.dateComponents([.year, .month, .day], from: Date())
                parts.hour = clock.hour
                parts.minute = clock.minute
                return Calendar.current.date(from: parts) ?? Date()
            },
            set: {
                let parts = Calendar.current.dateComponents([.hour, .minute], from: $0)
                LififyNotifications.setClock(weekday: weekday, hour: parts.hour ?? 8, minute: parts.minute ?? 0)
                briefingRevision += 1
            }
        )
    }

}

/// The briefing times per weekday.
private struct BriefingWeekBoard: View {
    @AppStyle private var style
    var master: Bool
    var revision: Int
    var time: (Int) -> Binding<Date>
    var changed: () -> Void
    @State private var editing: Int?

    var body: some View {
        let _ = revision
        let accent = style.accent
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                ForEach(BriefingSchedule.weekdays, id: \.self) { weekday in
                    let on = LififyNotifications.dayEnabled(weekday)
                    Button {
                        LififyNotifications.setDayEnabled(weekday, !on)
                        changed()
                    } label: {
                        Text(BriefingWeek.abbreviation(weekday))
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(on && master ? accent : Color.secondary.opacity(0.16), in: Circle())
                            .foregroundStyle(on && master ? (style.scheme == .dark ? Color.black : Color.white) : Color.secondary)
                    }
                    .buttonStyle(.plain)
                    .disabled(!master)
                }
            }
            HStack(spacing: 4) {
                ForEach(BriefingSchedule.weekdays, id: \.self) { weekday in
                    let on = master && LififyNotifications.dayEnabled(weekday)
                    Button {
                        editing = editing == weekday ? nil : weekday
                    } label: {
                        Text(timeLabel(weekday))
                            .font(.caption2.monospacedDigit().weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(
                                editing == weekday ? accent.opacity(0.18) : Color.secondary.opacity(0.08),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(!on)
                    .opacity(on ? 1 : 0.35)
                }
            }
            if let editing {
                DatePicker(
                    BriefingSchedule.weekdayLabel(editing),
                    selection: time(editing),
                    displayedComponents: .hourAndMinute
                )
                .disabled(!master)
            }
        }
        .padding(.vertical, 4)
    }

    /// Formats a weekday's time.
    private func timeLabel(_ weekday: Int) -> String {
        let clock = LififyNotifications.clock(for: weekday)
        return String(format: "%02d:%02d", clock.hour, clock.minute)
    }
}

/// Finance settings: the accounts, links to the grouped pages, and the lock.
private struct FinanceSettingsView: View {
    @State private var showingNewAccount = false
    @State private var editedAccount: Account?

    var body: some View {
        AppForm {
            AccountsSection(showingNew: $showingNewAccount, edited: $editedAccount)
            Section {
                NavigationLink {
                    FinanceImportSettingsView()
                } label: {
                    SettingsCategoryLabel(title: Strings.General.bankImportAndTradeRepublic, systemImage: "square.and.arrow.down.fill")
                }
                NavigationLink {
                    ShortcutsSettingsView()
                } label: {
                    SettingsCategoryLabel(title: Strings.General.shortcutsAndNotices, systemImage: "bolt.fill")
                }
                NavigationLink {
                    PortfolioSettingsView()
                } label: {
                    SettingsCategoryLabel(title: Strings.General.portfolio, systemImage: "chart.line.uptrend.xyaxis")
                }
                NavigationLink {
                    FinanceAlertsSettingsView()
                } label: {
                    SettingsCategoryLabel(title: Strings.General.budgetAndAlerts, systemImage: "gauge.with.needle.fill")
                }
            } header: {
                Text(Strings.General.moreSettings)
            }
            .appGlassRow()
            FinanceLockSection()
        }
        .accountEditor(showingNew: $showingNewAccount, edited: $editedAccount)
        .appGlassList()
        .navigationTitle(Strings.General.finance)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Which part of the import page shows: everything from Settings, or only the way a Home
/// reminder asks for.
enum FinanceImportFocus: Equatable {
    /// The bank file import and the Trade Republic sign-in.
    case all
    /// Only the bank file import, with the account already chosen.
    case statement(UUID)
    /// Only the Trade Republic sign-in and its PDF statements.
    case tradeRepublic
}

/// Getting bookings in: bank files, the Trade Republic sign-in, and its PDF statements.
struct FinanceImportSettingsView: View {
    var focus: FinanceImportFocus = .all
    @Environment(\.modelContext) private var context
    @Query private var entries: [LedgerEntry]
    @StateObject private var importModel = DataImportViewModel()
    @State private var showingImportAssignments = false
    @State private var importingBank = false
    @State private var importingTradeRepublic = false

    var body: some View {
        AppForm {
            if focus != .tradeRepublic {
                FinanceImportSettings(viewModel: importModel, importingBank: $importingBank)
            }
            if !isStatementFocus {
                TradeRepublicSignInControls(
                    showsSkip: false,
                    onUploadStatement: { importingTradeRepublic = true }
                ) {}
            }
        }
        .onAppear(perform: chooseFocusedAccount)
        .appGlassList()
        .navigationTitle(Strings.General.bankImport2)
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(
            isPresented: $importingTradeRepublic,
            allowedContentTypes: [.pdf],
            allowsMultipleSelection: false
        ) { result in
            if case let .success(urls) = result, let url = urls.first {
                importModel.importTradeRepublic(from: url, context: context, existingEntries: entries)
            } else if case let .failure(error) = result {
                importModel.message = error.localizedDescription
            }
        }
        .sheet(item: $importModel.review) { review in
            ImportReviewSheet(review: review) { updated in
                importModel.finishReview(updated, context: context)
            }
        }
        .alert(Strings.General.lifify, isPresented: Binding(
            get: { importModel.message != nil && importModel.review == nil },
            set: { if !$0 { importModel.message = nil } }
        )) {
            Button("OK") {
                importModel.message = nil
                // After an import, its automatic assignments come up for a check.
                showingImportAssignments = AssignmentInbox.waitingSources(context: context).contains(.bankImport)
            }
        } message: {
            Text(importModel.message ?? "")
        }
        .sheet(isPresented: $showingImportAssignments) {
            AssignmentReviewView(sources: [.bankImport])
        }
    }

    /// Whether the page shows only the bank file import.
    private var isStatementFocus: Bool {
        if case .statement = focus { true } else { false }
    }

    /// Chooses the reminder's account as the import destination, unless one is chosen already.
    private func chooseFocusedAccount() {
        guard case .statement(let accountID) = focus, importModel.destination == nil else { return }
        importModel.destination = .account(accountID)
    }
}

/// The portfolio's fee, ETF data, rebalancing tolerance, return scenario, dividends, and interest.
private struct PortfolioSettingsView: View {
    @AppStorage(TradeFeePreference.storageKey) private var defaultTradeFeeCents = TradeFeePreference.defaultCents
    @State private var feeText = ""
    @AppStorage(ReturnScenario.enabledKey) private var scenarioEnabled = false
    @AppStorage(DividendReportBuilder.incomeKey) private var dividendsAsIncome = false
    @AppStorage(CashInterest.enabledKey) private var interestEnabled = false
    @AppStorage(CashInterest.rateKey) private var interestPercent = CashInterest.standardPercent

    var body: some View {
        AppForm {
            Section {
                NavigationLink {
                    FundDataSettingsView()
                } label: {
                    SettingsCategoryLabel(title: Strings.General.etfData, systemImage: "doc.text.magnifyingglass")
                }
                NavigationLink {
                    ReturnScenarioSettingsView()
                } label: {
                    SettingsCategoryLabel(title: Strings.General.returnScenario, systemImage: "percent",
                                          value: scenarioEnabled ? Strings.General.on : Strings.General.off)
                }
            } header: {
                Text(Strings.General.dataAndForecast)
            }
            .appGlassRow()
            Section {
            HStack {
                SettingLabel(
                    title: Strings.General.feePerBooking,
                    detail: Strings.General.suggestedAsTheFeeForEvery
                )
                Spacer()
                TextField("1,00", text: $feeText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 90)
                Text("€")
                    .foregroundStyle(.secondary)
            }
            RebalanceToleranceRow()
            Toggle(isOn: $dividendsAsIncome) {
                SettingLabel(
                    title: Strings.General.planDividends,
                    detail: Strings.General.theExpectedPayoutsOfYourPositions
                )
            }
            Toggle(isOn: $interestEnabled) {
                SettingLabel(
                    title: Strings.General.planInterest,
                    detail: Strings.General.theForecastAddsInterestOnThe
                )
            }
            if interestEnabled {
                HStack {
                    Text(Strings.General.yearlyRate)
                    Spacer()
                    TextField(CashInterest.standardPercent.formatted(), value: $interestPercent, format: .number.precision(.fractionLength(0...2)))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 80)
                    Text("%").foregroundStyle(.secondary)
                }
            }
            } header: {
                InfoHeader(Strings.General.feesAndPlanning, info: Strings.General.eachPortfolioIsLinkedToOne)
            }
            .appGlassRow()
        }
        .appGlassList()
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle(Strings.General.portfolio)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if feeText.isEmpty {
                feeText = TradeFeePreference.editString(cents: defaultTradeFeeCents)
            }
        }
        .onChange(of: feeText) {
            guard let cents = Money.cents(from: feeText), cents >= 0 else { return }
            defaultTradeFeeCents = cents
        }
    }
}

/// Budget alerts, the emergency fund, and the period review notice.
private struct FinanceAlertsSettingsView: View {
    @AppStorage(PeriodReviewNotifier.enabledKey) private var reviewNotice = false

    var body: some View {
        AppForm {
            BudgetAlertSection()
            EmergencyFundSection()
            Section {
                Toggle(isOn: $reviewNotice) {
                    SettingLabel(
                        title: Strings.General.periodReview,
                        detail: Strings.General.whenAPeriodEndsSalaryPeriod
                    )
                }
            } header: {
                Text(Strings.General.review)
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(Strings.General.budgetAndAlerts)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Challenge settings: categories, calendar sync, and a link to the rewards.
private struct ChallengeSettingsView: View {
    @AppStorage(ChallengeCategoryStore.revisionKey) private var categoryRevision = 0
    @State private var editedCategory: CustomChallengeCategory?
    @State private var showingNewCategory = false

    var body: some View {
        let _ = categoryRevision
        AppForm {
            Section {
                ForEach(ChallengeCategoryStore.all()) { category in
                    Button {
                        editedCategory = category
                    } label: {
                        HStack {
                            Text(category.name)
                                .foregroundStyle(.primary)
                            Spacer()
                            if category.separate {
                                Text(Strings.General.separate)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            ChallengeCategoryStore.remove(category.id)
                        } label: {
                            Label(Strings.General.delete, systemImage: "trash")
                        }
                    }
                }
                Button(Strings.General.addCategory) { showingNewCategory = true }
            } header: {
                InfoHeader(Strings.General.categories, info: Strings.General.sportAbstinenceAndOtherAlwaysExist)
            }
            .appGlassRow()
            Section {
                NavigationLink {
                    SystemCalendarSyncView()
                } label: {
                    SettingsCategoryLabel(title: Strings.General.calendarReminders, systemImage: "arrow.triangle.2.circlepath")
                }
                NavigationLink {
                    RewardSettingsView()
                } label: {
                    SettingsCategoryLabel(title: Strings.General.rewards, systemImage: "gift.fill")
                }
            } header: {
                Text(Strings.General.moreSettings)
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(Strings.General.achievements)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingNewCategory) {
            CustomCategoryEditor(existing: nil) { _ in }
        }
        .sheet(item: $editedCategory) { category in
            CustomCategoryEditor(existing: category) { _ in }
        }
    }
}

/// How rewards scale: the streak freeze price, the streak multipliers, and the milestone bonus.
private struct RewardSettingsView: View {
    @AppStorage(StreakSettings.freezeFactorKey) private var freezeFactor = 10
    @State private var factorText = ""
    @State private var pickedStreak = StreakSettings.thresholds[0]

    var body: some View {
        AppForm {
            Section {
                TextField(Strings.General.factor, text: $factorText)
                    .keyboardType(.numberPad)
            } header: {
                InfoHeader(Strings.General.streakFreeze, info: Strings.General.aFreezeSavesAStreakAcross)
            }
            .appGlassRow()
            Section {
                EvenBubbleRow(spacing: 8, lineSpacing: 8) {
                    ForEach(StreakSettings.thresholds, id: \.self) { threshold in
                        Button {
                            pickedStreak = threshold
                        } label: {
                            ChoiceBubble(title: "\(threshold)×", selected: pickedStreak == threshold)
                        }
                        .buttonStyle(.plain)
                    }
                }
                MultiplierRow(threshold: pickedStreak)
                    .id(pickedStreak)
            } header: {
                InfoHeader(Strings.General.streakMultiplier, info: Strings.General.fromAStreakLengthOn3)
            }
            .appGlassRow()
            Section {
                ForEach(AbstinenceDifficulty.allCases) { difficulty in
                    MilestoneMultiplierRow(difficulty: difficulty)
                }
            } header: {
                InfoHeader(Strings.General.milestoneBonus, info: Strings.General.eachMilestoneStepReachedPaysXp)
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(Strings.General.rewards)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if factorText.isEmpty {
                factorText = String(max(freezeFactor, 1))
            }
        }
        .onChange(of: factorText) {
            if factorText.isEmpty { return }
            guard let value = StreakSettings.wholeFactor(from: factorText) else {
                factorText = String(max(freezeFactor, 1))
                return
            }
            freezeFactor = value
        }
    }
}

/// Edits a streak multiplier.
private struct MultiplierRow: View {
    let threshold: Int
    @State private var text: String

    init(threshold: Int) {
        self.threshold = threshold
        _text = State(initialValue: StreakSettings.editString(for: threshold))
    }

    var body: some View {
        HStack {
            Text("\(Strings.General.after) \(threshold)×")
            Spacer()
            TextField("1", text: $text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 72)
        }
        .onChange(of: text) {
            guard let value = StreakSettings.parseMultiplier(text) else { return }
            StreakSettings.setMultiplier(value, for: threshold)
        }
    }
}

/// Edits an abstinence multiplier.
private struct MilestoneMultiplierRow: View {
    let difficulty: AbstinenceDifficulty
    @State private var text: String

    init(difficulty: AbstinenceDifficulty) {
        self.difficulty = difficulty
        _text = State(initialValue: MilestoneBonus.multiplier(difficulty).formatted(.number.precision(.fractionLength(0...2))))
    }

    var body: some View {
        HStack {
            Text(difficulty.label)
            Spacer()
            Text("×").foregroundStyle(.secondary)
            TextField("1", text: $text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 72)
        }
        .onChange(of: text) {
            guard let value = StreakSettings.parseMultiplier(text) else { return }
            MilestoneBonus.set(value, for: difficulty)
        }
    }
}

/// A settings row label with its explanation behind an "i" right after the title, so the hint
/// sits at the control it explains without small print under it.
struct SettingLabel: View {
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 4) {
            Text(title)
            InfoButton(text: detail)
        }
    }
}

struct MeasureField: View {
    let title: String
    @Binding var text: String

    var body: some View {
        HStack {
            TextField("0", text: $text)
                .keyboardType(.decimalPad)
            Text(title)
                .foregroundStyle(.secondary)
        }
    }
}

/// The profile photo.
struct ProfileAvatar: View {
    var side: CGFloat
    @AppStorage(ProfilePhotoStore.revisionKey) private var revision = 0

    var body: some View {
        let _ = revision
        Group {
            if let data = ProfilePhotoStore.load(), let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .resizable()
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: side, height: side)
        .clipShape(Circle())
    }
}

/// Health settings.
private struct HealthSettingsView: View {
    @AppStorage(RestChime.storageKey) private var restChimeID = 1005
    @AppStorage(MealCapture.saveKey) private var saveMealPhotos = false
    @AppStorage(ProgressiveOverload.stepKey) private var overloadStep = ProgressiveOverload.defaultStepKg
    @State private var geminiKey = ""

    var body: some View {
        AppForm {
            Section {
                Toggle(Strings.General.saveNewPhotosToTheLibrary, isOn: $saveMealPhotos)
                SecureField(Strings.General.geminiKey, text: $geminiKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } header: {
                InfoHeader(Strings.General.nutrition, info: Strings.General.mealPhotosStayInTheApp)
            }
            .appGlassRow()
            Section {
                NavigationLink {
                    RestChimePicker(selection: $restChimeID)
                } label: {
                    SettingsCategoryLabel(title: Strings.General.chime, systemImage: "bell.fill",
                                          value: RestChime.tones.first { $0.id == restChimeID }?.name ?? RestChime.selectedName)
                }
                Stepper(value: $overloadStep, in: 0.5...10, step: 0.5) {
                    LabeledContent(Strings.General.weightStep, value: "\(WorkoutFormat.weight(overloadStep)) kg")
                }
            } header: {
                InfoHeader(Strings.General.training, info: Strings.General.theChimePlaysWhenTheRest)
            }
            .appGlassRow()
            AppleHealthSection()
        }
        .appGlassList()
        .navigationTitle(Strings.General.health)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            geminiKey = KeychainStore.string(account: MealRecognition.keyAccount) ?? ""
        }
        .onChange(of: geminiKey) {
            let trimmed = geminiKey.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                KeychainStore.remove(account: MealRecognition.keyAccount)
            } else {
                KeychainStore.set(trimmed, account: MealRecognition.keyAccount)
            }
        }
    }
}

/// Picks the rest sound.
private struct RestChimePicker: View {
    @Binding var selection: Int

    var body: some View {
        List(RestChime.tones) { tone in
            Button {
                selection = tone.id
                RestChime.preview(tone.id)
            } label: {
                HStack {
                    Text(tone.name)
                        .foregroundStyle(.primary)
                    Spacer()
                    if tone.id == selection {
                        Image(systemName: "checkmark")
                            .appAccentForeground()
                    }
                }
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(Strings.General.chime)
        .navigationBarTitleDisplayMode(.inline)
    }
}
