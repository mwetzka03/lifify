import LififyCore
import LififyFinance
import SwiftUI

/// The contract terms of a fixed cost: term end, notice, renewal, and the reminder.
struct ContractTermsFields: View {
    @Binding var draft: FixedCostDraft

    var body: some View {
        Section {
            Toggle(Strings.Finance.contractTerms, isOn: $draft.hasTerms)
            if draft.hasTerms {
                AppDateField(title: Strings.Finance.termEndsOn, selection: $draft.terms.termEnd)
                noticeRow
                Stepper(value: $draft.terms.renewalMonths, in: 0...36) {
                    LabeledContent(Strings.Finance.renewsBy, value: renewalText)
                }
                Stepper(value: $draft.terms.reminderDays, in: 0...90) {
                    LabeledContent(Strings.Finance.reminderBefore, value: Strings.General.days3(draft.terms.reminderDays))
                }
                deadlineText
            }
        } header: {
            Text(Strings.Finance.contract)
        }
    }

    /// The notice period as a number and a unit.
    private var noticeRow: some View {
        HStack {
            Stepper(value: $draft.terms.noticeValue, in: 0...36) {
                LabeledContent(Strings.Finance.notice, value: "\(draft.terms.noticeValue)")
            }
            Picker(Strings.Finance.unit, selection: $draft.terms.noticeUnit) {
                ForEach(ContractTerms.NoticeUnit.allCases) { Text($0.label).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
        }
    }

    /// The renewal in months, or that the contract simply ends.
    private var renewalText: String {
        draft.terms.renewalMonths == 0
            ? Strings.Finance.simplyEnds
            : Strings.Finance.months(draft.terms.renewalMonths)
    }

    /// The next last day to cancel, as the rules compute it.
    @ViewBuilder
    private var deadlineText: some View {
        if let deadline = ContractRules.deadline(draft.terms, now: FinanceClock.now) {
            Text(Strings.Finance.cancelByReminderOn(AppDate.numeric(deadline.lastCancelDay), AppDate.numeric(deadline.reminderDay)))
                .font(.caption)
                .foregroundStyle(.secondary)
        } else {
            Text(Strings.Finance.noCancellationNeededTheContractEnds)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
