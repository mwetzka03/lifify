import Foundation
import LififyCore
import LififyFinance
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// After a Sparkasse or Trade Republic notice, Home asks for an import until the import is done.
    @Suite("Import reminder after notices")
    @MainActor
    struct ImportReminderTests {
        private let sparkasseText = "Du hast 12,50 € bei Bäckerei Müller ausgegeben"

        /// Inserts the Sparkasse and Trade Republic checking accounts.
        private func accounts(_ store: TestStore) throws -> (sparkasse: Account, tradeRepublic: Account) {
            let giro = Account(name: "Sparkasse Giro", isMain: true)
            let tr = Account(name: "Trade Republic")
            store.context.insert(giro)
            store.context.insert(tr)
            try store.context.save()
            return (giro, tr)
        }

        /// Books one Sparkasse notice at the given hour of 5 March 2026.
        private func notice(_ store: TestStore, hour: Int, text: String? = nil, bank: BankNoticeBank = .sparkasse) {
            BankNoticeIntake.commit(
                text: text ?? "Du hast \(hour),50 € bei Bäckerei \(hour) ausgegeben",
                bank: bank,
                context: store.context,
                now: date(2026, 3, 5, hour)
            )
        }

        @Test func aNoticeAsksForTheImportOfItsAccount() async throws {
            try await withTestStore { store in
                let (giro, _) = try accounts(store)
                #expect(ImportReminders.due().isEmpty)
                notice(store, hour: 9)
                notice(store, hour: 10)
                let due = ImportReminders.due()
                #expect(due == [ImportReminder(accountID: giro.id, bank: .sparkasse, noticeCount: 2)])
            }
        }

        @Test func theXHidesTheReminderUntilTheNextNotice() async throws {
            try await withTestStore { store in
                _ = try accounts(store)
                notice(store, hour: 9)
                let giro = try #require(ImportReminders.due().first)
                ImportReminders.dismiss(accountID: giro.accountID, now: date(2026, 3, 5, 11))
                #expect(ImportReminders.due().isEmpty)
                notice(store, hour: 12)
                #expect(ImportReminders.due().map(\.noticeCount) == [2])
            }
        }

        @Test func aSuccessfulImportHidesTheReminder() async throws {
            try await withTestStore { store in
                let (giro, _) = try accounts(store)
                notice(store, hour: 9)
                notice(store, hour: 10, text: "15,90 € bei Lieferando ausgegeben", bank: .tradeRepublic)
                #expect(ImportReminders.due().count == 2)

                let row = BankImportService.imported(
                    date: date(2026, 3, 5), title: "Bäckerei 9", amount: -950, senderIBAN: "", recipientIBAN: "",
                    legacyIBAN: "", legacyTitle: "Bäckerei 9", details: "Verwendungszweck: Kartenzahlung", trade: nil, distinct: "x"
                )
                // The import notes the time it finishes, so the clock stands between the notices.
                FinanceClock.fix(date(2026, 3, 5, 11))
                defer { FinanceClock.fix(nil) }
                _ = try BankImportApplier.apply(
                    document: BankImportDocument(rows: [row]), to: .account(giro.id), detectDuplicates: true, context: store.context
                )
                #expect(ImportReminders.due().map(\.bank) == [.tradeRepublic])

                ImportReminders.recordTradeRepublicSync(now: date(2026, 3, 5, 13))
                #expect(ImportReminders.due().isEmpty)
                // The count starts again after the import.
                notice(store, hour: 14)
                #expect(ImportReminders.due().map(\.noticeCount) == [1])
            }
        }

        @Test func theSettingTurnsTheReminderOff() async throws {
            try await withTestStore { store in
                _ = try accounts(store)
                notice(store, hour: 9)
                store.defaults.set(false, forKey: ImportReminders.enabledKey)
                #expect(ImportReminders.due().isEmpty)
                store.defaults.set(true, forKey: ImportReminders.enabledKey)
                #expect(ImportReminders.due().count == 1)
            }
        }

        @Test func payPalAndUnbookedNoticesNeverAsk() async throws {
            try await withTestStore { store in
                _ = try accounts(store)
                BankNoticeIntake.commit(
                    text: "Sie haben eine Zahlung über 10,99 € EUR an Netflix.com gesendet",
                    bank: .paypal,
                    context: store.context,
                    now: date(2026, 3, 5, 9)
                )
                #expect(try store.context.fetch(FetchDescriptor<LedgerEntry>()).count == 1)
                #expect(ImportReminders.due().isEmpty)
                // The same notice again is a duplicate and books nothing, so it does not count.
                notice(store, hour: 10, text: sparkasseText)
                notice(store, hour: 10, text: sparkasseText)
                #expect(ImportReminders.due().map(\.noticeCount) == [1])
            }
        }

        @Test func theReminderSurvivesAFinanceBackup() async throws {
            try await withTestStore { store in
                _ = try accounts(store)
                notice(store, hour: 9)
                let before = ImportReminders.all()
                let data = try BackupService.exportData(
                    accounts: store.all(), entries: store.all(), splits: [], fixedCosts: [], variableBudgets: [], pools: [],
                    forecasts: [], shopping: [], debts: [], groups: [], lines: [], holdings: [],
                    calendarEvents: [], challenges: [], completions: [], challengeGroups: [],
                    coinTransactions: [], rewards: [], purchases: [], bucketItems: [],
                    scope: .finance
                )
                LinkTable.clear(.importReminder)
                try BackupService.restore(data: data, into: store.context)
                #expect(ImportReminders.all() == before)
                #expect(ImportReminders.due().count == 1)
            }
        }
    }
}
