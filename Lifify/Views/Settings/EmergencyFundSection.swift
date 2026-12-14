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
                LabeledContent(Strings.Finance.yellowFrom, value: Strings.Finance.months2(yellow))
            }
            Stepper(value: $green, in: yellow...36) {
                LabeledContent(Strings.Finance.greenAbove, value: Strings.Finance.months2(green))
            }
        } header: {
            InfoHeader(Strings.General.emergencyFund, info: Strings.Finance.theEmergencyFundMilestoneShowsHow)
        }
        .appGlassRow()
    }
}
