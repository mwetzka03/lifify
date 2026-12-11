import LififyCore
import SwiftUI

/// Turns the evening wrap-up's daily notice on and sets its time.
struct EveningWrapUpSection: View {
    @AppStorage(EveningWrapUp.enabledKey) private var enabled = false
    @AppStorage(EveningWrapUp.hourKey) private var hour = 20
    @AppStorage(EveningWrapUp.minuteKey) private var minute = 30

    var body: some View {
        Section {
            Toggle(L("Tagesabschluss am Abend", "Evening wrap-up"), isOn: $enabled)
            if enabled {
                DatePicker(L("Uhrzeit", "Time"), selection: time, displayedComponents: .hourAndMinute)
            }
        } header: {
            InfoHeader("", info: L(
                "Eine Mitteilung zur gewählten Zeit öffnet den Tagesabschluss. Ab 18 Uhr bietet Home ihn auch ohne Mitteilung an.",
                "A notice at the chosen time opens the wrap-up. From 6 pm Home offers it without a notice too."
            ))
        }
        .appGlassRow()
        .onChange(of: enabled) { reschedule() }
        .onChange(of: hour) { reschedule() }
        .onChange(of: minute) { reschedule() }
    }

    /// The notice time as a date for the picker.
    private var time: Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: .now) ?? .now },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                hour = parts.hour ?? 20
                minute = parts.minute ?? 30
            }
        )
    }

    /// Plans the notice again after a change.
    private func reschedule() {
        Task { await EveningWrapUp.reschedule() }
    }
}
