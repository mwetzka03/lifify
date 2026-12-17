import Foundation
import LififyCore
import LififyFinance
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Contract terms of fixed costs: the last day to cancel, renewals, reminders, and storage.
    @Suite("Contract terms")
    @MainActor
    struct ContractTermsTests {
        private let now = date(2026, 6, 15)

        private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
            Calendar.current.startOfDay(for: date(year, month, day))
        }

        @Test func theLastDayToCancelIsTheTermEndMinusTheNotice() throws {
            let terms = ContractTerms(termEnd: date(2026, 12, 31), noticeValue: 3, noticeUnit: .months, reminderDays: 14)
            let deadline = try #require(ContractRules.deadline(terms, now: now))
            #expect(deadline.termEnd == day(2026, 12, 31))
            #expect(deadline.lastCancelDay == day(2026, 9, 30))
            #expect(deadline.reminderDay == day(2026, 9, 16))
            let weekly = ContractTerms(termEnd: date(2026, 7, 31), noticeValue: 2, noticeUnit: .weeks)
            #expect(ContractRules.deadline(weekly, now: now)?.lastCancelDay == day(2026, 7, 17))
        }

        @Test func aMissedDeadlineMovesToTheNextRenewal() throws {
            let terms = ContractTerms(termEnd: date(2026, 12, 31), noticeValue: 3, noticeUnit: .months, renewalMonths: 12)
            let deadline = try #require(ContractRules.deadline(terms, now: date(2026, 10, 1)))
            #expect(deadline.termEnd == day(2027, 12, 31))
            #expect(deadline.lastCancelDay == day(2027, 9, 30))
            let monthly = ContractTerms(termEnd: date(2025, 1, 31), noticeValue: 0, noticeUnit: .days, renewalMonths: 1)
            #expect(ContractRules.deadline(monthly, now: now)?.termEnd == day(2026, 6, 30))
        }

        @Test func aContractWithoutRenewalEndsWithoutDeadline() {
            let terms = ContractTerms(termEnd: date(2026, 7, 1), noticeValue: 1, noticeUnit: .months, renewalMonths: 0)
            #expect(ContractRules.deadline(terms, now: now) == nil)
        }

        @Test func remindersComeForRunningCostsAtNine() async throws {
            try await withTestStore { _ in
                let gym = FixedCost(name: "Fitnessstudio", amountCents: 3_000)
                let ended = FixedCost(name: "Altes Abo", amountCents: 999, isActive: false)
                ContractTermsStore.set(ContractTerms(termEnd: date(2026, 12, 31), noticeValue: 3), for: gym.id)
                ContractTermsStore.set(ContractTerms(termEnd: date(2026, 12, 31), noticeValue: 3), for: ended.id)
                let reminders = ContractTermsStore.reminders(costs: [gym, ended], now: now)
                #expect(reminders.map(\.id) == ["contract-\(gym.id.uuidString)"])
                let parts = Calendar.current.dateComponents([.year, .month, .day, .hour], from: try #require(reminders.first).wanted)
                #expect(parts == DateComponents(year: 2026, month: 9, day: 16, hour: 9))
            }
        }

        @Test func theDraftStoresAndRemovesTerms() async throws {
            try await withTestStore { store in
                var draft = FixedCostDraft(cost: nil)
                draft.name = "Handy"
                draft.amountText = "20"
                draft.hasTerms = true
                draft.terms = ContractTerms(termEnd: date(2027, 3, 31), noticeValue: 1)
                let cost = try #require(draft.save(into: nil, context: store.context))
                #expect(ContractTermsStore.terms(for: cost.id)?.termEnd == date(2027, 3, 31))
                var edit = FixedCostDraft(cost: cost)
                #expect(edit.hasTerms)
                edit.hasTerms = false
                edit.save(into: cost, context: store.context)
                #expect(ContractTermsStore.terms(for: cost.id) == nil)
            }
        }

        @Test func termsSurviveAFinanceBackupAndGoWithTheirCost() async throws {
            try await withTestStore { store in
                let cost = FixedCost(name: "Strom", amountCents: 9_000)
                store.context.insert(cost)
                try store.context.save()
                let terms = ContractTerms(termEnd: date(2027, 1, 31), noticeValue: 6, noticeUnit: .weeks, renewalMonths: 24, reminderDays: 30)
                ContractTermsStore.set(terms, for: cost.id)
                let data = try BackupService.exportAll(context: store.context, scope: .finance, workoutSnapshot: nil)
                ContractTermsStore.reset()
                try BackupService.restore(data: data, into: store.context)
                #expect(ContractTermsStore.terms(for: cost.id) == terms)
                let restored = try #require(try store.context.fetch(FetchDescriptor<FixedCost>()).first)
                store.context.delete(restored)
                try store.context.save()
                LinkCleanup.run(context: store.context)
                #expect(ContractTermsStore.all().isEmpty)
            }
        }
    }
}
