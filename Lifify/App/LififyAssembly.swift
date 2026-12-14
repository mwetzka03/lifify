import LififyChallenges
import LififyCore
import LififyFinance
import LififyHealth
import SwiftData

/// Connects the packages. It runs once before any store is used.
@MainActor
enum LififyAssembly {
    private static var installed = false

    /// Connects the packages once.
    static func install() {
        guard !installed else { return }
        installed = true
        // A widget check-off runs in the app's process and books at once (WidgetCheckOffIntent).
        WidgetCheckOffBooking.bookQueue = { WidgetPublisher.bookWidgetQueue(folder: $0) }
        AppDefaults.registerCaches {
            HistoricalPriceStore.clearCache()
            HoldingLotStore.clearCache()
            SavingsPlanStore.clearCache()
            HoldingMaintenance.clearCache()
            ClosedPositionStore.clearCache()
            HoldingMarketStore.clearCache()
            PortfolioLinkStore.clearCache()
            TransferForecastStore.clearCache()
            NoticeTemplateStore.clearCache()
            ChallengeTimeStore.clearCache()
            ChallengeCategoryStore.clearCache()
            StreakSettings.clearCache()
            AbstinenceSettings.clearCache()
            WorkoutLinkStore.clearCache()
            MealLog.clearCache()
        }
        ChallengeRecords.bridge()
        FinanceRecords.bridge()
        HealthRecords.bridge()
        HealthHooks.install()
        ChallengeHooks.abstinenceChanged = { context in
            await DailyBriefingService.scheduleAbstinence(context: context)
        }
    }
}
