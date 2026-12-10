import AppIntents
import LififyCore

/// Opens the app at a screen, for the Control Center controls.
///
/// Compiled into the app and the widget extension; because it opens the app, the system runs it in
/// the app's process, which then shows the screen.
struct OpenLififyRouteIntent: AppIntent {
    static var title: LocalizedStringResource { "Lifify öffnen" }
    static var isDiscoverable: Bool { false }
    static var openAppWhenRun: Bool { true }

    @Parameter(title: "Ziel")
    var route: String

    /// Creates an empty intent for the system.
    init() {}

    /// Creates the intent of one screen.
    init(route: String) {
        self.route = route
    }

    /// Hands the screen to the app.
    @MainActor
    func perform() async throws -> some IntentResult {
        NotificationRoute.open(route)
        return .result()
    }
}

/// Starts the next planned training, or opens the training board without one.
struct StartTrainingControlIntent: AppIntent {
    static var title: LocalizedStringResource { "Training starten" }
    static var isDiscoverable: Bool { false }
    static var openAppWhenRun: Bool { true }

    /// Picks the training from the latest widget snapshot and opens it.
    @MainActor
    func perform() async throws -> some IntentResult {
        NotificationRoute.open(ControlRoute.startTraining(snapshot: WidgetStore.read()))
        return .result()
    }
}
