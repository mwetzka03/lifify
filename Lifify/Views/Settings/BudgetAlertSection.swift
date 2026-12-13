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
            Toggle(L("Budget-Warnungen", "Budget warnings"), isOn: $enabled)
            if enabled {
                Toggle(L("Variable Kosten und Pools", "Variable costs and pools"), isOn: $budgets)
                if budgets {
                    Stepper(value: $first, in: 50...95, step: 5) {
                        LabeledContent(L("Erste Warnung", "First warning"), value: "\(first) %")
                    }
                    Stepper(value: $second, in: 100...150, step: 5) {
                        LabeledContent(L("Zweite Warnung", "Second warning"), value: "\(second) %")
                    }
                }
                Toggle(L("Tagesbudget überschritten", "Daily budget exceeded"), isOn: $daily)
            }
        } header: {
            InfoHeader(L("Budget-Warnungen", "Budget warnings"), info: L(
                "Lifify meldet sich, wenn eine variable Kostenposition oder ein Pool einen Teil seines Budgets erreicht: zuerst bei der ersten Schwelle (Standard 80 %), dann bei der zweiten (Standard 100 %). „Tagesbudget überschritten“ meldet, wenn du heute mehr ausgegeben hast, als dein Tagesbudget erlaubt. Jede Schwelle meldet sich nur einmal pro Zeitraum.",
                "Lifify notifies you when a variable cost or a pool reaches part of its budget: first at the first threshold (80 % by default), then at the second (100 % by default). \"Daily budget exceeded\" tells you when you spent more today than your daily budget allows. Each threshold notifies only once per period."
            ))
        }
        .appGlassRow()
    }
}
