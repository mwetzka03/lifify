import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI
import UserNotifications

/// The app entry point. It opens the database before the first screen.
@main
struct LififyApp: App {
    @State private var containerResult: Result<ModelContainer, Error>

    init() {
        LaunchTrace.mark("app init")
        UNUserNotificationCenter.current().delegate = NotificationCenterDelegate.shared
        LififyAssembly.install()
        AppClock.resetSimulatedDay()
        let result = LaunchTrace.measure("open database") { StoreRecoveryService.openContainer() }
        _containerResult = State(initialValue: result)
        if case .success(let container) = result {
            LififyDatabase.container = container
            LaunchTrace.measure("legacy migration") { LegacyDataMigration.run() }
            SimulatedDayLedger.rollbackIfOnRealDay(context: container.mainContext)
            StepUpdates.install()
        }
        LaunchTrace.mark("app init done")
    }

    var body: some Scene {
        WindowGroup {
            switch containerResult {
            case .success(let container):
                AppEntryView()
                    .modelContainer(container)
            case .failure(let error):
                StoreFailureView(error: error) { container in
                    LififyDatabase.container = container
                    containerResult = .success(container)
                }
            }
        }
    }
}

