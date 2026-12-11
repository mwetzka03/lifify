import LififyCore
import LififyFinance
import SwiftUI

/// The marks of the emergency fund's traffic light, in months of fixed and variable costs.
struct EmergencyFundSection: View {
    @AppStorage(EmergencyCoverage.yellowKey) private var yellow = EmergencyCoverage.standardYellow
    @AppStorage(EmergencyCoverage.greenKey) private var green = EmergencyCoverage.standardGreen

    var body: some View {
        Section {
            Stepper(value: $yellow, in: 1...max(green, 1)) {
                LabeledContent(L("Gelb ab", "Yellow from"), value: L("\(yellow) Monaten", "\(yellow) months"))
            }
            Stepper(value: $green, in: yellow...36) {
                LabeledContent(L("Grün über", "Green above"), value: L("\(green) Monaten", "\(green) months"))
            }
        } header: {
            InfoHeader(L("Notgroschen", "Emergency fund"), info: L(
                "Der Notgroschen-Meilenstein zeigt, wie viele Monate fixer und variabler Kosten er deckt. Darunter ist die Ampel rot.",
                "The emergency-fund milestone shows how many months of fixed and variable costs it covers. Below yellow the light is red."
            ))
        }
        .appGlassRow()
    }
}
