import LififyCore
import SwiftUI

/// The person's quiet hours and the most notices per hour.
struct NoticeLimitsSection: View {
    @AppStorage(NoticeRules.quietStartKey) private var quietStart = NoticeRules.standard.quietStart
    @AppStorage(NoticeRules.quietEndKey) private var quietEnd = NoticeRules.standard.quietEnd
    @AppStorage(NoticeRules.perHourKey) private var perHour = NoticeRules.standard.perHour
    /// Called after a change so pending notices are planned again.
    let onChange: () -> Void

    var body: some View {
        Section {
            hourPicker(Strings.General.quietHoursFrom, info: Strings.General.quietHoursFromInfo, selection: $quietStart)
            hourPicker(Strings.General.quietHoursUntil, info: Strings.General.quietHoursUntilInfo, selection: $quietEnd)
            Picker(selection: $perHour) {
                ForEach(1...4, id: \.self) { Text("\($0)").tag($0) }
            } label: {
                SettingLabel(title: Strings.General.noticesPerHour, detail: Strings.General.noticesPerHourInfo)
            }
        } header: {
            InfoHeader(Strings.General.noticeLimits, info: Strings.General.noticeLimitsInfo)
        }
        .appGlassRow()
        .onChange(of: quietStart) { onChange() }
        .onChange(of: quietEnd) { onChange() }
        .onChange(of: perHour) { onChange() }
    }

    /// A picker over the 24 full hours of the day.
    private func hourPicker(_ title: String, info: String, selection: Binding<Int>) -> some View {
        Picker(selection: selection) {
            ForEach(0..<24, id: \.self) { Text(String(format: "%02d:00", $0)).tag($0) }
        } label: {
            SettingLabel(title: title, detail: info)
        }
    }
}
