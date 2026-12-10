import AppIntents
import LififyCore
import WidgetKit

/// Books a challenge from the widget's check button.
///
/// The intent is compiled into the app and the widget extension. As a `LiveActivityIntent` the
/// system runs it in the app's process, so the check-off counts at once with all the app's rules,
/// while the widget extension never opens the database. Where the app's booking is not available,
/// the check-off waits in the queue and the app books it when it next runs.
struct WidgetCheckOffIntent: LiveActivityIntent {
    static var title: LocalizedStringResource { "Challenge abhaken" }
    static var isDiscoverable: Bool { false }

    @Parameter(title: "Challenge")
    var challengeID: String

    /// Creates an empty intent for the system.
    init() {}

    /// Creates the intent of one challenge.
    init(challengeID: UUID) {
        self.challengeID = challengeID.uuidString
    }

    /// Queues the check-off, books it when running in the app, and updates the widgets.
    @MainActor
    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: challengeID) {
            WidgetCheckOffBooking.submit(WidgetCheckOff(challengeID: id, date: .now))
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
