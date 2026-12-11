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
        .navigationTitle(L("Einstellungen", "Settings"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarTitleDisplayMode(.inline)
    }

    /// The profile row.
    private func profileRow(_ subtitle: String) -> some View {
        let trimmed = userName.trimmingCharacters(in: .whitespacesAndNewlines)
        return HStack(spacing: 14) {
            ProfileAvatar(side: 64)
            VStack(alignment: .leading, spacing: 2) {
                Text(trimmed.isEmpty ? L("Name", "Name") : trimmed)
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
    static var toggle: String { L("Entwicklermodus", "Developer mode") }
}

/// Appearance, briefing, developer mode, then version last. The person lives under User.
enum GeneralSettingsOrder {
    static let sections = ["appearance", "briefing", "developer", "version"]
}

/// Texts of the editors.
enum EditorCopy {
    static var moreSettings: String { L("Weitere Einstellungen", "More settings") }
    static let moreStartsClosed = true
}

/// One settings entry.
private struct SettingsCategoryLabel: View {
    @AppStyle private var style
    let title: String
    let systemImage: String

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
        }
    }
}

/// General settings: appearance, a link to the notifications, developer mode, and the version.
private struct GeneralSettingsView: View {
    @Environment(\.modelContext) private var context
    @AppStorage("appLanguage") private var language = "de"
    @AppStorage("appTheme") private var theme = AppTheme.system.rawValue
    @AppStorage(AppPalette.storageKey) private var palette = AppPalette.green.rawValue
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
                Picker(L("Sprache", "Language"), selection: $language) {
                    Text("Deutsch").tag("de")
                    Text("English").tag("en")
                }
                Picker(L("Erscheinungsbild", "Appearance"), selection: $theme) {
                    ForEach(AppTheme.allCases) { Text($0.label).tag($0.rawValue) }
                }
                Picker(L("Stil", "Style"), selection: $palette) {
                    ForEach(AppPalette.allCases) { Text($0.label).tag($0.rawValue) }
                }
            } header: {
                Text(L("Darstellung", "Appearance"))
            } footer: {
                Text(L(
                    "Alles bleibt auf diesem Gerät. Es gibt kein Konto in der Cloud.",
                    "Everything stays on this device. There is no cloud account."
                ))
            }
            .appGlassRow()
            Section {
                NavigationLink {
                    NotificationSettingsView()
                } label: {
                    SettingLabel(title: L("Mitteilungen", "Notifications"),
                                 detail: L("Tägliches Briefing und Tagesabschluss.", "Daily briefing and evening wrap-up."))
                }
            }
            .appGlassRow()
            Section {
                Toggle(DeveloperCopy.toggle, isOn: developerModeBinding)
                if developerMode {
                    DatePicker(L("Aktueller Tag", "Current day"), selection: simulatedDay, displayedComponents: .date)
                    let _ = tradeRepublicSampleRevision
                    NavigationLink {
                        TradeRepublicSampleView()
                    } label: {
                        Label(TradeRepublicCopy.extract, systemImage: "doc.on.doc")
                    }
                    Button(role: .destructive) {
                        confirmsWalletReset = true
                    } label: {
                        Label(L("Wallet leeren", "Clear wallet"), systemImage: "trash")
                    }
                }
            } footer: {
                Text(L(
                    "Der Tag gilt für Home, Challenges und den Kalender. Finanzen bleiben beim echten Datum.",
                    "The day applies to Home, challenges, and the calendar. Finance stays on the real date."
                ))
            }
            .appGlassRow()
            Section {
                LabeledContent(L("Version", "Version"), value: AppChrome.version)
            }
            .appGlassRow()
        }
        .confirmationDialog(
            L("Wallet leeren?", "Clear the wallet?"),
            isPresented: $confirmsWalletReset,
            titleVisibility: .visible
        ) {
            Button(L("Verlauf löschen und auf 0 setzen", "Delete history and set to 0"), role: .destructive) {
                WalletReset.clear(context: context)
            }
        } message: {
            Text(L(
                "Alle Coin-Buchungen werden endgültig gelöscht. Haken, Käufe, Level und Meilensteine bleiben.",
                "All coin bookings are deleted for good. Check-offs, purchases, levels, and milestones stay."
            ))
        }
        .appGlassList()
        .navigationTitle(L("Allgemein", "General"))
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
                Toggle(L("Tägliches Briefing", "Daily briefing"), isOn: $briefingEnabled)
                BriefingWeekBoard(
                    master: briefingEnabled,
                    revision: briefingRevision,
                    time: briefingBinding
                ) {
                    briefingRevision += 1
                }
            } footer: {
                Text(L(
                    "Tippe einen Tag an, um das Briefing an- oder auszuschalten. Die Uhrzeit steht darunter.",
                    "Tap a day to turn the briefing on or off. The time sits underneath."
                ))
            }
            .appGlassRow()
            EveningWrapUpSection()
        }
        .onChange(of: briefingEnabled) { Task { await DailyBriefingService.refresh(context: context) } }
        .onChange(of: briefingRevision) { Task { await DailyBriefingService.refresh(context: context) } }
        .appGlassList()
        .navigationTitle(L("Mitteilungen", "Notifications"))
        .navigationBarTitleDisplayMode(.inline)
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
                    SettingLabel(title: L("Import und Trade Republic", "Import and Trade Republic"),
                                 detail: L("Bankdateien, Trade-Republic-Anmeldung und PDF.", "Bank files, Trade Republic sign-in, and PDF."))
                }
                NavigationLink {
                    ShortcutsSettingsView()
                } label: {
                    SettingLabel(title: L("Kurzbefehle und Mitteilungen", "Shortcuts and notices"),
                                 detail: L("Bankmitteilungen als Buchung.", "Bank notices as bookings."))
                }
                NavigationLink {
                    PortfolioSettingsView()
                } label: {
                    SettingLabel(title: L("Depot", "Portfolio"),
                                 detail: L("Gebühr, ETF-Daten, Rebalancing, Rendite, Dividenden, Zinsen.", "Fee, ETF data, rebalancing, returns, dividends, interest."))
                }
                NavigationLink {
                    FinanceAlertsSettingsView()
                } label: {
                    SettingLabel(title: L("Budget und Hinweise", "Budget and alerts"),
                                 detail: L("Budgetwarnung, Notgroschen, Zeitraumsrückblick.", "Budget alert, emergency fund, period review."))
                }
            }
            .appGlassRow()
            FinanceLockSection()
        }
        .accountEditor(showingNew: $showingNewAccount, edited: $editedAccount)
        .appGlassList()
        .navigationTitle(L("Finanzen", "Finance"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Getting bookings in: bank files, the Trade Republic sign-in, and its PDF statements.
private struct FinanceImportSettingsView: View {
    @Environment(\.modelContext) private var context
    @Query private var entries: [LedgerEntry]
    @StateObject private var importModel = DataImportViewModel()
    @State private var showingImportAssignments = false
    @State private var importingBank = false
    @State private var importingTradeRepublic = false

    var body: some View {
        AppForm {
            FinanceImportSettings(viewModel: importModel, importingBank: $importingBank)
            TradeRepublicSignInControls(
                showsSkip: false,
                onUploadStatement: { importingTradeRepublic = true }
            ) {}
        }
        .appGlassList()
        .navigationTitle(L("Import", "Import"))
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
        .alert(L("Lifify", "Lifify"), isPresented: Binding(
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
            HStack {
                SettingLabel(
                    title: L("Gebühr pro Buchung", "Fee per booking"),
                    detail: L("Einmal pro Kauf oder Verkauf, nicht pro Stück.", "Once per buy or sale, not per share.")
                )
                Spacer()
                TextField("1,00", text: $feeText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 90)
                Text("€")
                    .foregroundStyle(.secondary)
            }
            NavigationLink {
                FundDataSettingsView()
            } label: {
                SettingLabel(
                    title: L("ETF-Daten", "ETF data"),
                    detail: L("Zusammensetzungen aktualisieren oder eigene Dateien laden.", "Refresh holdings or load your own files.")
                )
            }
            NavigationLink {
                ReturnScenarioSettingsView()
            } label: {
                LabeledContent(
                    L("Renditeszenario", "Return scenario"),
                    value: scenarioEnabled ? L("An", "On") : L("Aus", "Off")
                )
            }
            RebalanceToleranceRow()
            Toggle(isOn: $dividendsAsIncome) {
                SettingLabel(
                    title: L("Dividenden einplanen", "Plan dividends"),
                    detail: L("Erwartete Dividenden zählen als Einnahme.", "Expected dividends count as income.")
                )
            }
            Toggle(isOn: $interestEnabled) {
                SettingLabel(
                    title: L("Zinsen einplanen", "Plan interest"),
                    detail: L("Auf den erwarteten Monatsend-Stand des Depot-Girokontos, mit Zinseszins.", "On the expected month-end balance of the portfolio's checking account, compounded.")
                )
            }
            if interestEnabled {
                HStack {
                    Text(L("Zinssatz pro Jahr", "Yearly rate"))
                    Spacer()
                    TextField(CashInterest.standardPercent.formatted(), value: $interestPercent, format: .number.precision(.fractionLength(0...2)))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 80)
                    Text("%").foregroundStyle(.secondary)
                }
            }
            } footer: {
                Text(L("Jedes Depot hängt an einem Girokonto.", "Each portfolio is linked to one checking account."))
            }
            .appGlassRow()
        }
        .appGlassList()
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle(L("Depot", "Portfolio"))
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
                        title: L("Zeitraumsrückblick", "Period review"),
                        detail: L("Eine Mitteilung, wenn ein Zeitraum endet.", "One notice when a period ends.")
                    )
                }
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(L("Budget und Hinweise", "Budget and alerts"))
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
                                Text(L("Separat", "Separate"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            ChallengeCategoryStore.remove(category.id)
                        } label: {
                            Label(L("Löschen", "Delete"), systemImage: "trash")
                        }
                    }
                }
                Button(L("Kategorie hinzufügen", "Add category")) { showingNewCategory = true }
            } header: {
                Text(L("Kategorien", "Categories"))
            } footer: {
                Text(L(
                    "Sport, Abstinenz und Sonstiges gibt es immer. Eine eigene Kategorie kann eine eigene Überschrift bekommen.",
                    "Sport, abstinence, and other always exist. A custom category can have its own heading."
                ))
            }
            .appGlassRow()
            Section {
                NavigationLink {
                    SystemCalendarSyncView()
                } label: {
                    Label(L("Kalender & Erinnerungen", "Calendar & Reminders"), systemImage: "arrow.triangle.2.circlepath")
                }
            }
            .appGlassRow()
            Section {
                NavigationLink {
                    RewardSettingsView()
                } label: {
                    SettingLabel(title: L("Belohnungen", "Rewards"),
                                 detail: L("Streak-Freeze, Streak-Multiplikator und Meilenstein-Bonus.", "Streak freeze, streak multiplier, and milestone bonus."))
                }
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(L("Erfolge", "Achievements"))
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
                TextField(L("Faktor", "Factor"), text: $factorText)
                    .keyboardType(.numberPad)
            } header: {
                Text(L("Streak-Freeze", "Streak freeze"))
            } footer: {
                Text(L(
                    "Ein Extra-Freeze kostet diesen Faktor mal die Basis-Belohnung. Standard ist 10.",
                    "An extra freeze costs this factor times the base reward. The default is 10."
                ))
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
                Text(L("Streak-Multiplikator", "Streak multiplier"))
            } footer: {
                Text(L(
                    "Der Faktor gilt auf die Basis-Belohnung. Bei mehreren Stufen zählt nur die höchste.",
                    "The factor applies to the base reward. When several steps are reached, only the highest one counts."
                ))
            }
            .appGlassRow()
            Section {
                ForEach(AbstinenceDifficulty.allCases) { difficulty in
                    MilestoneMultiplierRow(difficulty: difficulty)
                }
            } header: {
                Text(L("Meilenstein-Bonus", "Milestone bonus"))
            } footer: {
                Text(L(
                    "Jede erreichte Meilenstein-Stufe bringt XP und Coins mal diesem Faktor, je nach Schwierigkeit des Meilensteins, auch bei Abstinenz.",
                    "Each milestone step reached pays XP and coins times this factor, by the milestone's difficulty, abstinence included."
                ))
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(L("Belohnungen", "Rewards"))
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
            Text("\(L("Nach", "After")) \(threshold)×")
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

/// One body measurement.
/// A settings row label with a short explanation right under its title, so the hint sits at the
/// control it explains instead of in a long footer under the whole section.
struct SettingLabel: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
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
                Toggle(L("Aufnahmen in der Galerie sichern", "Save new photos to the library"), isOn: $saveMealPhotos)
                SecureField(L("Gemini-Schlüssel", "Gemini key"), text: $geminiKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } header: {
                Text(L("Ernährung", "Nutrition"))
            } footer: {
                Text(L(
                    "Fotos bleiben in der App. In die Galerie nur, wenn der Schalter an ist. Der Schlüssel bleibt auf dem Gerät.",
                    "Photos stay in the app. They reach the library only when the switch is on. The key stays on this device."
                ))
            }
            .appGlassRow()
            Section {
                NavigationLink {
                    RestChimePicker(selection: $restChimeID)
                } label: {
                    LabeledContent(L("Klingelton", "Chime"), value: RestChime.tones.first { $0.id == restChimeID }?.name ?? RestChime.selectedName)
                }
                Stepper(value: $overloadStep, in: 0.5...10, step: 0.5) {
                    LabeledContent(L("Gewichtsstufe", "Weight step"), value: "\(WorkoutFormat.weight(overloadStep)) kg")
                }
            } header: {
                Text(L("Training", "Training"))
            } footer: {
                Text(L(
                    "Der Ton beendet die Satzpause. Die Stufe erhöht den Gewichtsvorschlag, wenn im letzten Training alle Wiederholungen geschafft wurden.",
                    "The chime ends a rest period. The step raises the suggested weight when the last workout reached every rep."
                ))
            }
            .appGlassRow()
            AppleHealthSection()
        }
        .appGlassList()
        .navigationTitle(L("Gesundheit", "Health"))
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
        .navigationTitle(L("Klingelton", "Chime"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
