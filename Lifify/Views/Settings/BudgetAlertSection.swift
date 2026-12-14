import LififyCore
import LififyFinance
import SwiftUI

/// The switches and thresholds of the budget warnings.
struct BudgetAlertSection: View {
    @AppStorage(BudgetAlertSettings.enabledKey) private var enabled = true
    @AppStorage(BudgetAlertSettings.budgetsKey) private var budgets = true
    @AppStorage(BudgetAlertSettings.dailyKey) private var daily = true
    @AppStorage(BudgetAlertSettings.firstKey) private var first = BudgetAlertSettings.defaultFirst
    @AppStorage(BudgetAlertSettings.secondKey) private var second = BudgetAlertSettings.defaultSecond

    var body: some View {
        Section {
            Toggle(Strings.Finance.budgetWarnings, isOn: $enabled)
            if enabled {
                Toggle(Strings.Finance.variableCostsAndPools, isOn: $budgets)
                if budgets {
                    Stepper(value: $first, in: 50...95, step: 5) {
                        LabeledContent(Strings.Finance.firstWarning, value: "\(first) %")
                    }
                    Stepper(value: $second, in: 100...150, step: 5) {
                        LabeledContent(Strings.Finance.secondWarning, value: "\(second) %")
                    }
                }
                Toggle(Strings.Finance.dailyBudgetExceeded, isOn: $daily)
            }
        } header: {
            InfoHeader(Strings.Finance.budgetWarnings, info: Strings.Finance.lififyNotifiesYouWhenAVariable)
        }
        .appGlassRow()
    }
}
