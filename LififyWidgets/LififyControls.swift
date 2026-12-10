import AppIntents
import LififyCore
import SwiftUI
import WidgetKit

/// Starts the next planned training from the Control Center.
@available(iOS 18.0, *)
struct StartTrainingControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "lifify.control.training") {
            ControlWidgetButton(action: StartTrainingControlIntent()) {
                Label(L("Training starten", "Start training"), systemImage: "figure.strengthtraining.traditional")
            }
        }
        .displayName("Training")
    }
}

/// Opens the nutrition board to log a meal.
@available(iOS 18.0, *)
struct LogMealControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "lifify.control.meal") {
            ControlWidgetButton(action: OpenLififyRouteIntent(route: ControlRoute.meal)) {
                Label(L("Mahlzeit eintragen", "Log a meal"), systemImage: "fork.knife")
            }
        }
        .displayName(LocalizedStringResource(stringLiteral: L("Mahlzeit", "Meal")))
    }
}

/// Shows the remaining budget and opens Home.
@available(iOS 18.0, *)
struct RemainingBudgetControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "lifify.control.budget", provider: BudgetValue()) { text in
            ControlWidgetButton(action: OpenLififyRouteIntent(route: ControlRoute.home)) {
                Label(text, systemImage: "eurosign.circle")
            }
        }
        .displayName(LocalizedStringResource(stringLiteral: L("Restbudget", "Remaining budget")))
    }

    /// Reads the remaining budget from the widget snapshot.
    struct BudgetValue: ControlValueProvider {
        var previewValue: String { "120 €" }

        /// The current amount, or the lock note.
        func currentValue() async throws -> String {
            ControlRoute.budgetText(snapshot: WidgetStore.read(), format: euros)
        }
    }
}
