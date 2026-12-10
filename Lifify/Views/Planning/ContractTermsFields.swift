import LififyCore
import LififyFinance
import SwiftUI

/// The contract terms of a fixed cost: term end, notice, renewal, and the reminder.
struct ContractTermsFields: View {
    @Binding var draft: FixedCostDraft

    var body: some View {
        Section {
            Toggle(L("Vertragsfristen", "Contract terms"), isOn: $draft.hasTerms)
            if draft.hasTerms {
                AppDateField(title: L("Laufzeit endet am", "Term ends on"), selection: $draft.terms.termEnd)
                noticeRow
                Stepper(value: $draft.terms.renewalMonths, in: 0...36) {
                    LabeledContent(L("Verlängert sich um", "Renews by"), value: renewalText)
                }
                Stepper(value: $draft.terms.reminderDays, in: 0...90) {
                    LabeledContent(L("Erinnerung vorher", "Reminder before"), value: L("\(draft.terms.reminderDays) Tage", "\(draft.terms.reminderDays) days"))
                }
                deadlineText
            }
        } header: {
            Text(L("Vertrag", "Contract"))
        }
    }

    /// The notice period as a number and a unit.
    private var noticeRow: some View {
        HStack {
            Stepper(value: $draft.terms.noticeValue, in: 0...36) {
                LabeledContent(L("Kündigungsfrist", "Notice"), value: "\(draft.terms.noticeValue)")
            }
            Picker(L("Einheit", "Unit"), selection: $draft.terms.noticeUnit) {
                ForEach(ContractTerms.NoticeUnit.allCases) { Text($0.label).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
        }
    }

    /// The renewal in months, or that the contract simply ends.
    private var renewalText: String {
        draft.terms.renewalMonths == 0
            ? L("endet einfach", "simply ends")
            : L("\(draft.terms.renewalMonths) Monate", "\(draft.terms.renewalMonths) months")
    }

    /// The next last day to cancel, as the rules compute it.
    @ViewBuilder
    private var deadlineText: some View {
        if let deadline = ContractRules.deadline(draft.terms, now: FinanceClock.now) {
            Text(L("Kündigen bis \(AppDate.numeric(deadline.lastCancelDay)) · Erinnerung am \(AppDate.numeric(deadline.reminderDay))",
                   "Cancel by \(AppDate.numeric(deadline.lastCancelDay)) · reminder on \(AppDate.numeric(deadline.reminderDay))"))
                .font(.caption)
                .foregroundStyle(.secondary)
        } else {
            Text(L("Keine Kündigung mehr nötig: Der Vertrag endet.", "No cancellation needed: the contract ends."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
