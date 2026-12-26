import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import Combine
import SwiftData
import SwiftUI

/// The tab bar with the work that runs around it.
struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query private var holdings: [PortfolioHolding]
    @Query private var calendarEvents: [ChallengeCalendarEvent]
    @Query private var challenges: [ChallengeItem]
    @AppStorage("appLanguage") private var language = "de"
    @AppStorage("appTheme") private var theme = AppTheme.system.rawValue
    @AppStorage(AppClock.modeKey) private var developerMode = false
    @AppStorage(AppClock.dayKey) private var developerDay = 0.0
    @StateObject private var workouts = WorkoutStore()
    @StateObject private var financeFilters = FinanceFilterStore()
    @State private var selectedTab = 0
    @State private var financePath = NavigationPath()
    @State private var healthPath = NavigationPath()
    @State private var financeLock = FinanceLock()
    @State private var resumeLocked = false
    @State private var leftForeground = false
    @State private var reviewSources: [AssignmentInbox.Source] = []
    @State private var showsWrapUp = false
    @State private var healthTile = 0

    /// The root screen of a tab.
    @ViewBuilder
    private func tabRoot(_ tab: AppTab) -> some View {
        switch tab.tag {
        case 1:
            FinanceLockGate(isSelected: selectedTab == tab.tag) {
                // Finance only lives while its tab is open: its queries over every booking would
                // otherwise redraw it in the background on each save elsewhere. The path and the
                // filters live up here, so the screen comes back where it was.
                if selectedTab == tab.tag {
                    NavigationStack(path: $financePath) {
                        DashboardView(isMainTab: true, path: $financePath)
                            .navigationDestination(for: FinanceRoute.self) { FinanceRouteScreen(route: $0) }
                    }
                } else {
                    Color.clear
                }
            }
        case 2:
            NavigationStack { ChallengesView() }
        case 3:
            NavigationStack(path: $healthPath) { HealthView(selectedTile: $healthTile) }
        case 4:
            NavigationStack { SettingsView() }
        default:
            NavigationStack { HomeView() }
        }
    }

    private var colorScheme: ColorScheme? {
        switch AppTheme(rawValue: theme) ?? .system {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            ForEach(AppTabs.items(), id: \.tag) { tab in
                tabRoot(tab)
                    .tabItem { AppSymbol.image(tab.symbol).accessibilityLabel(tab.title) }
                    .tag(tab.tag)
            }
        }
        .id(language)
        .environmentObject(workouts)
        .environmentObject(financeFilters)
        .environment(financeLock)
        .preferredColorScheme(colorScheme)
        // Rounded type throughout gives the app a friendlier, more playful voice.
        .fontDesign(.rounded)
        .appAccentTint()
        .task {
            LaunchTrace.mark("root task")
            LaunchTrace.measure("book due plans") { SavingsPlanRunner.bookDue(context: context) }
            LaunchTrace.measure("plan fixed costs") { SavingsPlanFixedCosts.sync(context: context) }
            LaunchTrace.measure("paypal names") { renamePayPalBookings() }
            await backfillTrainingEvents()
            LaunchTrace.mark("training events")
            await ProgressionService.refreshAndSettle(context: context, sessions: workouts.sessions)
            LaunchTrace.mark("progression")
            LaunchTrace.measure("nutrition") { NutritionLedger.settle(context: context, sessions: workouts.sessions) }
            LaunchTrace.measure("widgets") { WidgetPublisher.refresh(context: context, plans: workouts.plans, sessions: workouts.sessions) }
            LinkCleanup.observeDeletions(in: context)
            LaunchTrace.measure("link cleanup") { LinkCleanup.run(context: context) }
            OneTimeDay.repairOnce(context: context, events: (try? context.fetch(FetchDescriptor<ChallengeCalendarEvent>())) ?? [])
            // Plans for a fund not held yet get an empty position, priced by the refresh below.
            let added = SavingsPlanPositions.ensure(context: context)
            await MarketDataService.refresh(holdings: holdings + added, context: context)
            LaunchTrace.mark("prices")
            // Reminders are not needed for the first frame, so they wait until after the prices.
            await ContractTermsStore.scheduleReminders(costs: (try? context.fetch(FetchDescriptor<FixedCost>())) ?? [])
            await EveningWrapUp.reschedule()
            if let container = LififyDatabase.container { await HistoryPruning.prune(container: container) }
        }
        .onAppear {
            LaunchTrace.mark("root appear")
            LaunchTrace.watchMainThread()
            BirthdayBonusService.settle(context: context)
            openNotificationRoute()
        }
        .onReceive(NotificationCenter.default.publisher(for: NotificationRoute.didChange)) { _ in
            openNotificationRoute()
        }
        .onReceive(
            NotificationCenter.default.publisher(for: ModelContext.didSave)
                .debounce(for: .seconds(2), scheduler: DispatchQueue.main)
        ) { _ in
            LinkCleanup.runIfDeleted(context: context)
            Task {
                await BudgetAlertService.check(context: context)
                await DailyBriefingService.scheduleFollowUps(context: context, sessions: workouts.sessions)
            }
            WidgetPublisher.refresh(context: context, plans: workouts.plans, sessions: workouts.sessions)
        }
        .onChange(of: developerMode) { BirthdayBonusService.settle(context: context) }
        .onChange(of: developerDay) { BirthdayBonusService.settle(context: context) }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name.NSSystemTimeZoneDidChange)) { _ in
            AppClock.rebaseSimulatedDayToCurrentTimeZone()
            Task {
                await DailyBriefingService.refresh(context: context)
                await DailyBriefingService.scheduleAbstinence(context: context)
                await DailyBriefingService.scheduleFollowUps(context: context, sessions: workouts.sessions)
            }
        }
        .overlay { BadgeCelebrationOverlay() }
        .overlay { LevelUpOverlay() }
        .overlay {
            if resumeLocked {
                ZStack {
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .ignoresSafeArea()
                    LififyLoader()
                }
                .contentShape(Rectangle())
                .allowsHitTesting(true)
            }
        }
        .sheet(isPresented: Binding(get: { !reviewSources.isEmpty }, set: { if !$0 { reviewSources = [] } })) {
            AssignmentReviewView(sources: reviewSources)
        }
        .sheet(isPresented: $showsWrapUp) {
            EveningWrapUpView { NotificationRoute.open(ControlRoute.meal) }
        }
        .task(id: scenePhase) {
            switch scenePhase {
            case .background, .inactive:
                if scenePhase == .background {
                    financeLock.lock()
                    await UltronWriter.writeAtClose(context: context, workouts: workouts.sessions)
                }
                // The Face ID prompt makes the app inactive. That is not leaving the app.
                guard scenePhase == .background || !financeLock.isAuthenticating else { break }
                leftForeground = true
            case .active:
                if leftForeground {
                    // The overlay appears only when catching up is slow, and never during a training.
                    let overlay = Task { @MainActor in
                        try? await Task.sleep(for: WorkoutRunState.resumeOverlayDelay)
                        if !Task.isCancelled, WorkoutRunState.showsResumeOverlay(after: WorkoutRunState.resumeOverlayDelay) {
                            resumeLocked = true
                        }
                    }
                    await resumeForegroundWork()
                    overlay.cancel()
                    leftForeground = false
                    resumeLocked = false
                    refreshStalePrices()
                } else {
                    await resumeForegroundWork()
                }
                showWaitingAssignments()
            @unknown default:
                break
            }
        }
    }

    /// Gives the trainings of the last week that ended without a calendar event their event, once
    /// after the update that added this.
    private func backfillTrainingEvents() async {
        let key = "lifify.trainingEventBackfill.v1"
        if !AppDefaults.store.bool(forKey: key) {
            await WorkoutCalendarSync.backfillMissingEvents(sessions: workouts.sessions, context: context)
            AppDefaults.store.set(true, forKey: key)
        }
        // The first version named such events after the plan alone; they become series copies once.
        let repairKey = "lifify.trainingEventSeriesCopy.v1"
        if !AppDefaults.store.bool(forKey: repairKey) {
            await WorkoutCalendarSync.replacePlainCopies(sessions: workouts.sessions, context: context)
            AppDefaults.store.set(true, forKey: repairKey)
        }
    }

    /// Names older PayPal bookings after their real payee, once per launch and only where needed.
    private func renamePayPalBookings() {
        let entries = (try? context.fetch(FetchDescriptor<LedgerEntry>())) ?? []
        if PayPalBookings.rename(entries) > 0 { try? context.save() }
    }

    /// Asks about bookings from notices, or an earlier import, the person has not looked at yet.
    private func showWaitingAssignments() {
        guard reviewSources.isEmpty else { return }
        reviewSources = AssignmentInbox.waitingSources(context: context)
    }

    /// Opens the screen of a tapped notification. Finance stays behind its lock.
    private func openNotificationRoute() {
        let route = NotificationRoute.take()
        if let plan = WidgetRoute.plan(in: route) {
            openTraining(plan)
        } else if route == ProgressionNotices.route {
            selectedTab = 2
        } else if route == ControlRoute.meal || route == ControlRoute.training {
            selectedTab = 3
            healthTile = route == ControlRoute.meal ? 1 : 0
        } else if route == ControlRoute.home {
            selectedTab = 0
        } else if route == EveningWrapUp.route {
            showsWrapUp = true
        } else if route == PeriodReviewNotifier.route {
            selectedTab = 1
            financePath.append(FinanceRoute.periodReview)
        }
    }

    /// Opens a training from a widget. A session already on screen is never replaced.
    private func openTraining(_ plan: UUID) {
        selectedTab = 3
        guard healthPath.isEmpty else { return }
        healthPath.append(HealthRoute.session(plan))
    }

    /// Announces a newly finished period, when that is turned on.
    private func announcePeriodReview() async {
        let entries = (try? context.fetch(FetchDescriptor<LedgerEntry>())) ?? []
        let inputs = PeriodReviewBuilder.Inputs(entries: entries, splits: [], costs: [], budgets: [], pools: [])
        let periods = PeriodReviewBuilder.periods(
            mode: AppDefaults.store.string(forKey: "dashboardPeriodMode") ?? DashboardPeriodMode.calendarMonth.rawValue,
            entries: entries,
            forecasts: (try? context.fetch(FetchDescriptor<IncomeForecast>())) ?? [],
            accounts: (try? context.fetch(FetchDescriptor<Account>())) ?? []
        )
        if let period = PeriodReviewNotifier.periodToAnnounce(PeriodReviewBuilder.make(inputs, periods: periods)?.period) {
            await PeriodReviewNotifier.announce(period)
        }
    }

    /// Loads prices again on return when they are older than 15 minutes. Only on a real return:
    /// the cold launch loads them in its own task after the first frame. It runs on its own so a
    /// slow network never holds the resume overlay.
    private func refreshStalePrices() {
        Task { await MarketDataService.refreshIfStale(holdings: holdings, context: context) }
    }

    /// Refreshes calendar, bonuses, and notifications on return.
    private func resumeForegroundWork() async {
        await YummaiSyncService.syncIfConfigured(context: context, sessions: workouts.sessions)
        UltronInbox.run(context: context)
        await AppleHealthSync.refreshTodaySteps()
        if StepChallenge.goal > 0, let steps = await AppleHealthSync.summary() {
            StepChallenge.settle(days: steps.steps, context: context)
        }
        WidgetPublisher.refresh(context: context, plans: workouts.plans, sessions: workouts.sessions)
        await announcePeriodReview()
        await EventKitSyncService().sync(
            context: context,
            existingEvents: calendarEvents,
            existingChallenges: challenges,
            promptForAccess: false
        )
        AbstinenceService.settle(context: context)
        BirthdayBonusService.settle(context: context)
        await ProgressionService.refreshAndSettle(context: context, sessions: workouts.sessions)
        await DailyBriefingService.refresh(context: context)
        await DailyBriefingService.scheduleAbstinence(context: context)
        await DailyBriefingService.scheduleFollowUps(context: context, sessions: workouts.sessions)
        AutoBackup.runIfDue(context: context, workoutSnapshot: try workouts.exportSnapshotData())
    }
}
