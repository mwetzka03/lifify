import LififyCore
import SwiftUI

/// Turns the evening wrap-up's daily notice on and sets its time.
struct EveningWrapUpSection: View {
    @AppStorage(EveningWrapUp.enabledKey) private var enabled = false
    @AppStorage(EveningWrapUp.hourKey) private var hour = 20
    @AppStorage(EveningWrapUp.minuteKey) private var minute = 30

    var body: some View {
        Section {
            Toggle(Strings.General.eveningWrapUp2, isOn: $enabled)
            if enabled {
                DatePicker(Strings.General.time, selection: time, displayedComponents: .hourAndMinute)
            }
        } header: {
            InfoHeader(Strings.General.eveningWrapUp, info: Strings.General.aShortFlowInTheEvening)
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
