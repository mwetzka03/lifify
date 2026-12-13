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
                "Der Notgroschen-Meilenstein zeigt, wie viele Monate deiner fixen und variablen Kosten das liquide Geld decken würde, mit einer Ampel: rot unter der gelben Schwelle, gelb dazwischen, grün über der grünen Schwelle. Üblich sind 3 bis 6 Monate.",
                "The emergency-fund milestone shows how many months of your fixed and variable costs your liquid money would cover, with a traffic light: red below the yellow threshold, yellow in between, green above the green threshold. Three to six months is common."
            ))
        }
        .appGlassRow()
    }
}
