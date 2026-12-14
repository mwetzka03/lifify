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

/// Appearance, then the app (notifications and version), then developer mode. The person lives under User.
enum GeneralSettingsOrder {
    static let sections = ["appearance", "app", "developer"]
}

/// Texts of the editors.
enum EditorCopy {
    static var moreSettings: String { L("Weitere Einstellungen", "More settings") }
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
                    Text(L("Zufällig", "Random")).tag(AppPalette.randomRaw)
                }
            } header: {
                InfoHeader(L("Darstellung", "Appearance"), info: L(
                    "Sprache stellt alle Texte der App um. Erscheinungsbild „System“ folgt dem Hell- oder Dunkelmodus des iPhones, „Hell“ und „Dunkel“ legen ihn fest. Der Stil färbt Hintergrund, Karten, Tableiste, Links und Schalter, im hellen und im dunklen Modus je eigen; Einnahmen bleiben grün und Ausgaben rot. Zur Wahl stehen Jade, Ozean, Amethyst, Bordeaux, Messing, Polarlicht, Sunset und Aurora. „Zufällig“ wählt bei jedem Start einen der Stile, der bis zum Beenden der App bleibt. Alle Einstellungen und Daten bleiben auf diesem Gerät, es gibt kein Konto in der Cloud.",
                    "Language switches every text of the app. Appearance \"System\" follows the iPhone's light or dark mode, \"Light\" and \"Dark\" fix it. The style colors the background, cards, tab bar, links, and switches, each with its own light and dark look; income stays green and expenses red. The choices are Jade, Ocean, Amethyst, Bordeaux, Brass, Polar light, Sunset, and Aurora. \"Random\" picks one of the styles at each launch, kept until the app quits. All settings and data stay on this device; there is no cloud account."
                ))
            }
            .appGlassRow()
            Section {
                NavigationLink {
                    NotificationSettingsView()
                } label: {
                    SettingsCategoryLabel(title: L("Mitteilungen", "Notifications"), systemImage: "bell.badge.fill")
                }
                LabeledContent(L("Version", "Version"), value: AppChrome.version)
            } header: {
                Text(L("App", "App"))
            }
            .appGlassRow()
            Section {
                Toggle(isOn: developerModeBinding) {
                    SettingLabel(title: DeveloperCopy.toggle, detail: L(
                        "Zum Ausprobieren: Lifify tut so, als wäre ein anderer Tag. Haken, Coins und Streaks, die an diesem Tag entstehen, werden wieder entfernt, sobald du zum echten Tag zurückkehrst oder den Modus ausschaltest. Dein echtes Wallet ändert sich also nicht.",
                        "For trying things out: Lifify acts as if it were another day. Check-offs, coins, and streaks made on that day are removed again once you return to the real day or turn the mode off, so your real wallet does not change."
                    ))
                }
                if developerMode {
                    DatePicker(selection: simulatedDay, displayedComponents: .date) {
                        SettingLabel(title: L("Aktueller Tag", "Current day"), detail: L(
                            "Dieser Tag gilt für Home, Challenges und den Kalender. Finanzen rechnen weiter mit dem echten Datum, damit keine Buchung in einen falschen Zeitraum fällt.",
                            "This day applies to Home, challenges, and the calendar. Finance keeps using the real date, so no booking lands in the wrong period."
                        ))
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
                        Label(L("Wallet leeren", "Clear wallet"), systemImage: "trash")
                    }
                }
            } header: {
                Text(L("Entwicklung", "Development"))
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
            } header: {
                InfoHeader(L("Briefing am Morgen", "Morning briefing"), info: L(
                    "Eine Mitteilung pro Tag mit dem, was ansteht: heutige Termine, offene Challenges und erwartete Ausgaben. Tippe einen Wochentag an, um ihn an- oder auszuschalten; darunter stellst du für jeden Tag die Uhrzeit ein. Der obere Schalter schaltet alle Tage zusammen aus.",
                    "One notice a day with what is ahead: today's events, open challenges, and expected expenses. Tap a weekday to turn it on or off; below it you set the time for each day. The switch above turns all days off at once."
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
                    SettingsCategoryLabel(title: L("Bank-Import und Trade Republic", "Bank import and Trade Republic"), systemImage: "square.and.arrow.down.fill")
                }
                NavigationLink {
                    ShortcutsSettingsView()
                } label: {
                    SettingsCategoryLabel(title: L("Kurzbefehle und Mitteilungen", "Shortcuts and notices"), systemImage: "bolt.fill")
                }
                NavigationLink {
                    PortfolioSettingsView()
                } label: {
                    SettingsCategoryLabel(title: L("Depot", "Portfolio"), systemImage: "chart.line.uptrend.xyaxis")
                }
                NavigationLink {
                    FinanceAlertsSettingsView()
                } label: {
                    SettingsCategoryLabel(title: L("Budget und Hinweise", "Budget and alerts"), systemImage: "gauge.with.needle.fill")
                }
            } header: {
                Text(L("Weitere Einstellungen", "More settings"))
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
        .navigationTitle(L("Bank-Import", "Bank import"))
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
                NavigationLink {
                    FundDataSettingsView()
                } label: {
                    SettingsCategoryLabel(title: L("ETF-Daten", "ETF data"), systemImage: "doc.text.magnifyingglass")
                }
                NavigationLink {
                    ReturnScenarioSettingsView()
                } label: {
                    SettingsCategoryLabel(title: L("Renditeszenario", "Return scenario"), systemImage: "percent",
                                          value: scenarioEnabled ? L("An", "On") : L("Aus", "Off"))
                }
            } header: {
                Text(L("Daten und Prognose", "Data and forecast"))
            }
            .appGlassRow()
            Section {
            HStack {
                SettingLabel(
                    title: L("Gebühr pro Buchung", "Fee per booking"),
                    detail: L("Wird bei jedem Kauf und Verkauf, den du in Lifify einträgst, als Gebühr vorgeschlagen: einmal pro Buchung, nicht pro Stück. Bei Trade Republic ist das 1 €. Sparplan-Ausführungen sind meist gebührenfrei.", "Suggested as the fee for every buy and sale you enter in Lifify: once per booking, not per share. At Trade Republic it is 1 €. Savings plan executions are usually free.")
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
                    title: L("Dividenden einplanen", "Plan dividends"),
                    detail: L("Die erwarteten Ausschüttungen deiner Positionen erscheinen in der Finanzprognose als Einnahme am Zahltag, auf dem Girokonto des Depots. Ohne den Schalter zählen nur Dividenden, die schon gebucht sind.", "The expected payouts of your positions show in the finance forecast as income on their pay day, on the portfolio's checking account. Without the switch, only dividends already booked count.")
                )
            }
            Toggle(isOn: $interestEnabled) {
                SettingLabel(
                    title: L("Zinsen einplanen", "Plan interest"),
                    detail: L("Die Prognose rechnet Zinsen auf den erwarteten Stand des Depot-Girokontos am Monatsende, mit dem Zinssatz unten und Zinseszins. So siehst du, was das Guthaben über die Monate bringt.", "The forecast adds interest on the expected month-end balance of the portfolio's checking account, at the rate below and compounded, so you see what the cash earns over the months.")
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
            } header: {
                InfoHeader(L("Gebühren und Planung", "Fees and planning"), info: L("Jedes Depot hängt an einem Girokonto: Dort landen Dividenden und Zinsen, von dort gehen Käufe und Sparpläne ab. Das Girokonto wählst du beim Konto des Depots unter Finanzen › Konten.", "Each portfolio is linked to one checking account: dividends and interest land there, and buys and savings plans are paid from it. You pick it at the portfolio's account under Finance › Accounts."))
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
                        detail: L("Endet ein Zeitraum (Gehaltszeitraum oder Kalendermonat, wie auf Home gewählt), vergleicht der Rückblick deine Ausgaben je Kategorie mit dem Durchschnitt der bis zu sechs Zeiträume davor: rot, wo du mehr ausgegeben hast, grün, wo weniger. Der Schalter schickt dazu eine Mitteilung. Den Rückblick selbst findest du unter Finanzen › Weitere.", "When a period ends (salary period or calendar month, as chosen on Home), the review compares your spending per category with the average of up to six periods before: red where you spent more, green where less. The switch sends a notice for it. The review itself is under Finance › More.")
                    )
                }
            } header: {
                Text(L("Rückblick", "Review"))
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
                InfoHeader(L("Kategorien", "Categories"), info: L(
                    "Sport, Abstinenz und Sonstiges gibt es immer. Eigene Kategorien legst du hier an; tippen bearbeitet, wischen löscht. Eine Kategorie mit „Separat“ bekommt in Challenges eine eigene Überschrift, statt mit den übrigen zusammenzustehen.",
                    "Sport, abstinence, and other always exist. Add your own categories here; tap to edit, swipe to delete. A category marked \"Separate\" gets its own heading in Challenges instead of standing with the others."
                ))
            }
            .appGlassRow()
            Section {
                NavigationLink {
                    SystemCalendarSyncView()
                } label: {
                    SettingsCategoryLabel(title: L("Kalender & Erinnerungen", "Calendar & Reminders"), systemImage: "arrow.triangle.2.circlepath")
                }
                NavigationLink {
                    RewardSettingsView()
                } label: {
                    SettingsCategoryLabel(title: L("Belohnungen", "Rewards"), systemImage: "gift.fill")
                }
            } header: {
                Text(L("Weitere Einstellungen", "More settings"))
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
                InfoHeader(L("Streak-Freeze", "Streak freeze"), info: L(
                    "Ein Freeze rettet eine Streak über einen verpassten Tag. Einen zusätzlichen Freeze kaufst du im Shop; er kostet diesen Faktor mal ihre Basis-Coins, bei 10 Basis-Coins und Faktor 10 also 100 Coins. Standard ist 10.",
                    "A freeze saves a streak across a missed day. You buy an extra freeze in the shop; it costs this factor times its base coins, so 100 coins at 10 base coins and factor 10. The default is 10."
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
                InfoHeader(L("Streak-Multiplikator", "Streak multiplier"), info: L(
                    "Ab einer Streak-Länge (3×, 7× …) bringt jeder Haken mehr Coins: Basis-Coins mal Faktor. Wähle oben die Stufe und stelle darunter ihren Faktor ein. Sind mehrere Stufen erreicht, zählt nur die höchste; sie multiplizieren sich nicht.",
                    "From a streak length on (3×, 7× …) every check-off pays more coins: base coins times the factor. Pick the step above and set its factor below. When several steps are reached, only the highest counts; they do not multiply."
                ))
            }
            .appGlassRow()
            Section {
                ForEach(AbstinenceDifficulty.allCases) { difficulty in
                    MilestoneMultiplierRow(difficulty: difficulty)
                }
            } header: {
                InfoHeader(L("Meilenstein-Bonus", "Milestone bonus"), info: L(
                    "Jede erreichte Meilenstein-Stufe bringt XP und Coins mal dem Faktor ihrer Schwierigkeit. Das gilt auch für die Zeitstufen einer Abstinenz. Änderst du einen Faktor, ändern sich auch die XP schon erreichter Stufen; ihre Coins bleiben, wie sie gebucht wurden.",
                    "Each milestone step reached pays XP and coins times the factor of its difficulty. This includes an abstinence's time steps. A changed factor also changes the XP of steps already reached; their coins stay as they were booked."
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
                Toggle(L("Aufnahmen in der Galerie sichern", "Save new photos to the library"), isOn: $saveMealPhotos)
                SecureField(L("Gemini-Schlüssel", "Gemini key"), text: $geminiKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } header: {
                InfoHeader(L("Ernährung", "Nutrition"), info: L(
                    "Fotos von Mahlzeiten bleiben in der App; in die Galerie kommen neue Aufnahmen nur, wenn der Schalter an ist. Mit einem eigenen Gemini-Schlüssel schätzt Lifify Kalorien und Nährwerte aus dem Foto; dafür geht nur das Foto an Google. Der Schlüssel liegt im Schlüsselbund dieses Geräts und ist in keiner Sicherung.",
                    "Meal photos stay in the app; new shots reach the library only when the switch is on. With your own Gemini key, Lifify estimates calories and nutrients from the photo; only the photo goes to Google. The key sits in this device's keychain and in no backup."
                ))
            }
            .appGlassRow()
            Section {
                NavigationLink {
                    RestChimePicker(selection: $restChimeID)
                } label: {
                    SettingsCategoryLabel(title: L("Klingelton", "Chime"), systemImage: "bell.fill",
                                          value: RestChime.tones.first { $0.id == restChimeID }?.name ?? RestChime.selectedName)
                }
                Stepper(value: $overloadStep, in: 0.5...10, step: 0.5) {
                    LabeledContent(L("Gewichtsstufe", "Weight step"), value: "\(WorkoutFormat.weight(overloadStep)) kg")
                }
            } header: {
                InfoHeader(L("Training", "Training"), info: L(
                    "Der Klingelton erklingt, wenn die Satzpause vorbei ist. Die Gewichtsstufe ist der Schritt, um den Lifify das Gewicht einer Übung erhöht, wenn du im letzten Training alle Wiederholungen geschafft hast, z. B. 2,5 kg. Stagniert eine Übung drei Trainings lang, schlägt Lifify stattdessen eine leichtere Woche vor.",
                    "The chime plays when the rest between sets is over. The weight step is how much Lifify raises an exercise's weight once you reached every rep in the last workout, such as 2.5 kg. When an exercise stalls for three workouts, Lifify suggests a lighter week instead."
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
