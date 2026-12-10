import Foundation
import LififyCore
import LififyFinance
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Splitting an expense among people: debts, repayments, and what counts in budgets.
    @Suite("Split expenses")
    @MainActor
    struct ExpenseSplitTests {
        /// Inserts a 100 € dinner and returns it.
        private func dinner(in context: ModelContext) -> LedgerEntry {
            let entry = LedgerEntry(date: date(2026, 5, 2), title: "Abendessen", amountCents: -10_000, kind: .expense)
            context.insert(entry)
            try? context.save()
            return entry
        }

        private func entries(_ context: ModelContext) -> [LedgerEntry] {
            (try? context.fetch(FetchDescriptor<LedgerEntry>())) ?? []
        }

        @Test func onlyThePayersPartCountsAndARepaymentDoesNotCountTwice() async throws {
            try await withTestStore { store in
                let entry = dinner(in: store.context)
                let debts = ExpenseSplit.split(entry, among: [("Anna", 4_000), ("Ben", 3_000)], context: store.context)
                #expect(debts.count == 2)
                #expect(debts.allSatisfy { $0.direction == .owedToMe && !$0.isSettled })
                #expect(RefundLinkStore.countedExpenseCents(of: entry, entries: entries(store.context)) == 3_000)

                let anna = try #require(debts.first { $0.contactName == "Anna" })
                let partial = try #require(ExpenseSplit.bookRepayment(of: anna, cents: 1_500, date: date(2026, 5, 3), entries: entries(store.context), context: store.context))
                #expect(BookingClassification.isRefund(partial))
                #expect(RefundLinkStore.countedExpenseCents(of: entry, entries: entries(store.context)) == 3_000)
                #expect(!anna.isSettled)

                ExpenseSplit.bookRepayment(of: anna, cents: 9_999, date: date(2026, 5, 4), entries: entries(store.context), context: store.context)
                #expect(anna.isSettled)
                #expect(ExpenseSplit.repaidCents(ofDebt: anna.id, entries: entries(store.context)) == 4_000)
                #expect(RefundLinkStore.countedExpenseCents(of: entry, entries: entries(store.context)) == 3_000)
                #expect(ExpenseSplit.bookRepayment(of: anna, cents: 100, date: .now, entries: entries(store.context), context: store.context) == nil)
            }
        }

        @Test func aDebtSettledByHandStillKeepsTheShareOutOfTheBudget() async throws {
            try await withTestStore { store in
                let entry = dinner(in: store.context)
                let debt = try #require(ExpenseSplit.split(entry, among: [("Anna", 5_000)], context: store.context).first)
                debt.isSettled = true
                #expect(RefundLinkStore.countedExpenseCents(of: entry, entries: entries(store.context)) == 5_000)
                #expect(RefundLinkStore.realExpenseCents(of: entry, entries: entries(store.context)) == -5_000)
            }
        }

        @Test func sharesMustBeNamedPositiveAndWithinTheAmount() async throws {
            try await withTestStore { store in
                let entry = dinner(in: store.context)
                #expect(ExpenseSplit.split(entry, among: [("Anna", 6_000), ("Ben", 5_000)], context: store.context).isEmpty)
                #expect(ExpenseSplit.split(entry, among: [(" ", 1_000)], context: store.context).isEmpty)
                #expect(ExpenseSplit.split(entry, among: [("Anna", 0)], context: store.context).isEmpty)
                ExpenseSplit.split(entry, among: [("Anna", 6_000)], context: store.context)
                #expect(ExpenseSplit.split(entry, among: [("Ben", 5_000)], context: store.context).isEmpty)
                #expect(ExpenseSplit.equalShares(totalCents: -10_000, people: 2, payerShares: true) == [3_333, 3_333])
                #expect(ExpenseSplit.equalShares(totalCents: 10_000, people: 2, payerShares: false) == [5_000, 5_000])
            }
        }

        @Test func sharesAndRepaymentsSurviveAFinanceBackupAndLeaveWithTheirDebt() async throws {
            try await withTestStore { store in
                let entry = dinner(in: store.context)
                let debt = try #require(ExpenseSplit.split(entry, among: [("Anna", 4_000)], context: store.context).first)
                ExpenseSplit.bookRepayment(of: debt, cents: 1_000, date: date(2026, 5, 3), entries: entries(store.context), context: store.context)
                let data = try BackupService.exportAll(context: store.context, scope: .finance, workoutSnapshot: nil)
                try BackupService.restore(data: data, into: store.context)
                let restored = try #require(try store.context.fetch(FetchDescriptor<DebtEntry>()).first)
                #expect(ExpenseSplit.share(ofDebt: restored.id)?.cents == 4_000)
                #expect(ExpenseSplit.repaidCents(ofDebt: restored.id, entries: entries(store.context)) == 1_000)
                let counted = try #require(entries(store.context).first { $0.title == "Abendessen" })
                #expect(RefundLinkStore.countedExpenseCents(of: counted, entries: entries(store.context)) == 6_000)

                store.context.delete(restored)
                try store.context.save()
                LinkCleanup.run(context: store.context)
                #expect(LinkTable.map(.splitShare).isEmpty)
                #expect(LinkTable.map(.debtRepayment).isEmpty)
            }
        }
    }
}
