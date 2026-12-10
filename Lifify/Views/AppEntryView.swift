import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// Shows setup first and the main app afterward.
struct AppEntryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var accounts: [Account]
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @AppStorage("onboardingInProgress") private var onboardingInProgress = false
    @AppStorage("onboardingStep") private var onboardingStep = 0
    @AppStorage("appLanguage") private var language = "de"
    @State private var didCheckExistingInstallation = false

    var body: some View {
        Group {
            if !didCheckExistingInstallation {
                LaunchScreen()
            } else if hasCompletedOnboarding {
                RootView()
            } else {
                OnboardingView()
            }
        }
        .task {
            guard !didCheckExistingInstallation else { return }
            let hasMainAccount = accounts.contains(where: \.isMain)
            if hasCompletedOnboarding, !hasMainAccount {
                hasCompletedOnboarding = false
                onboardingInProgress = false
                onboardingStep = OnboardingResume.launchStep(isComplete: false, savedStep: onboardingStep)
            } else if !hasCompletedOnboarding {
                onboardingStep = OnboardingResume.launchStep(isComplete: false, savedStep: onboardingStep)
                if !onboardingInProgress, hasMainAccount {
                    hasCompletedOnboarding = true
                }
            }
            LaunchTrace.mark("entry check")
            LaunchTrace.measure("portfolio consolidation") { PortfolioConsolidation.consolidate(context: modelContext) }
            LaunchTrace.measure("saveback repair") { SavebackRepair.run(context: modelContext) }
            TradeRepublicSample.purgeLegacyPreferences()
            didCheckExistingInstallation = true
        }
        .environment(\.locale, AppDate.locale)
        .id(language)
        .onOpenURL { url in
            if let route = WidgetRoute.route(from: url) {
                NotificationRoute.open(route)
            } else {
                BankNoticeIntake.open(url, context: modelContext)
            }
        }
    }
}
