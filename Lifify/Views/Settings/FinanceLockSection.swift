import LififyCore
import LififyFinance
import SwiftUI

/// The switches of the Face ID lock. A change that weakens the lock needs the device owner.
struct FinanceLockSection: View {
    @Environment(FinanceLock.self) private var lock
    @AppStorage(FinanceLockSettings.enabledKey) private var isEnabled = true
    @AppStorage(FinanceLockSettings.widgetValuesKey) private var showsWidgetValues = false

    var body: some View {
        Section {
            Toggle(L("Finanzen mit Face ID sperren", "Lock Finance with Face ID"), isOn: lockBinding)
            if isEnabled {
                Toggle(L("Finanzwerte in Widgets zeigen", "Show finance values in widgets"), isOn: widgetBinding)
            }
        } header: {
            InfoHeader(L("Sperre", "Lock"), info: L(
                "Mit der Sperre öffnet Finanzen erst nach Face ID oder dem Gerätecode und bleibt offen, bis die App in den Hintergrund geht. Solange die Sperre an ist, zeigen die Widgets keine Beträge, außer du schaltest „Finanzwerte in Widgets zeigen“ ein.",
                "With the lock, Finance opens only after Face ID or the passcode and stays open until the app goes to the background. While the lock is on, widgets show no amounts unless you turn on \"Show finance values in widgets\"."
            ))
        }
        .appGlassRow()
    }

    /// Turning the lock off needs confirmation. Turning it on does not.
    private var lockBinding: Binding<Bool> {
        Binding(
            get: { isEnabled },
            set: { wanted in
                guard !wanted else {
                    isEnabled = true
                    return
                }
                Task { if await lock.confirmWeakening() { isEnabled = false } }
            }
        )
    }

    /// Showing amounts in widgets needs confirmation. Hiding them does not.
    private var widgetBinding: Binding<Bool> {
        Binding(
            get: { showsWidgetValues },
            set: { wanted in
                guard wanted else {
                    showsWidgetValues = false
                    return
                }
                Task { if await lock.confirmWeakening() { showsWidgetValues = true } }
            }
        )
    }
}
