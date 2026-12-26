import Foundation
import LififyChallenges
import LififyCore
import SwiftData
import Testing
@testable import Lifify

/// A stand-in for the folder `Eingang`.
@MainActor
final class MemoryInbox: UltronInboxSource {
    var stored: [String: Data] = [:]
    func files() -> [String] { Array(stored.keys) }
    func read(_ name: String) -> Data? { stored[name] }
    func remove(_ name: String) { stored[name] = nil }
}

extension LififyRuleTests {
    /// Taking the entries Ultron leaves behind.
    @Suite("Ultron inbox")
    @MainActor
    struct UltronInboxTests {
        private let code = "ABCDEFGHJKLMNPQRSTUVWXYZ23"
        private let now = date(2026, 7, 15)

        private func put(_ inbox: MemoryInbox, _ action: String, _ data: [String: JSONValue], id: String = UUID().uuidString, created: Date? = nil) throws {
            let entry = UltronEntry(id: id, created: Int((created ?? now).timeIntervalSince1970), action: action, data: data)
            inbox.stored["\(id).box"] = try UltronFiles.seal(entry, code: code)
        }

        @discardableResult
        private func run(_ inbox: MemoryInbox, _ store: TestStore, writing: Bool = true, areas: Set<UltronAreaName> = [.bookings, .challenges, .shopping, .debts]) -> UltronInboxResult {
            let actions = UltronActions(context: store.context, now: now, enabled: areas, allowsWriting: writing, defaults: AppDefaults.store)
            return UltronInbox.process(source: inbox, code: code, actions: actions, now: now)
        }

        private func all<T: PersistentModel>(_ store: TestStore, _ type: T.Type) -> [T] { (try? store.context.fetch(FetchDescriptor<T>())) ?? [] }

        private func setup(_ store: TestStore) -> Account {
            let giro = Account(name: "Giro", isMain: true)
            store.context.insert(giro)
            try? store.context.save()
            return giro
        }

        @Test func anExpenseGoesToTheMainAccountAndItsBudget() async throws {
            try await withTestStore { store in
                let giro = setup(store)
                let food = VariableBudget(name: "Essen", monthlyAmountCents: 30_000)
                store.context.insert(food)
                let inbox = MemoryInbox()
                try put(inbox, "add_booking", ["kind": .string("expense"), "title": .string("REWE"), "amount": .number(12.34), "budget": .string("Essen"), "date": .string("2026-07-14")])
                let result = run(inbox, store)
                #expect(result.applied == 1 && result.refused == 0)
                let entry = try #require(all(store, LedgerEntry.self).first)
                #expect(entry.amountCents == -1_234 && entry.accountID == giro.id && entry.title == "REWE")
                #expect(entry.variableBudgetID == food.id)
                #expect(inbox.stored.isEmpty)
                #expect(UltronDoneStore.results.last?.ok == true)
            }
        }

        @Test func aTransferNeedsTheTargetAccount() async throws {
            try await withTestStore { store in
                let giro = setup(store)
                let spar = Account(name: "Tagesgeld")
                store.context.insert(spar)
                let inbox = MemoryInbox()
                try put(inbox, "add_booking", ["kind": .string("transfer"), "title": .string("Rücklage"), "amount": .number(50)])
                #expect(run(inbox, store).refused == 1)
                try put(inbox, "add_booking", ["kind": .string("transfer"), "title": .string("Rücklage"), "amount": .number(50), "to_account": .string("Tagesgeld")])
                #expect(run(inbox, store).applied == 1)
                let entry = try #require(all(store, LedgerEntry.self).first)
                #expect(entry.fromAccountID == giro.id && entry.toAccountID == spar.id && entry.amountCents == 5_000)
            }
        }

        @Test func invalidBookingsAreRefusedAndChangeNothing() async throws {
            try await withTestStore { store in
                _ = setup(store)
                let inbox = MemoryInbox()
                try put(inbox, "add_booking", ["kind": .string("expense"), "title": .string("x"), "amount": .number(-5)])
                try put(inbox, "add_booking", ["kind": .string("expense"), "title": .string("x")])
                try put(inbox, "add_booking", ["kind": .string("gift"), "title": .string("x"), "amount": .number(5)])
                try put(inbox, "add_booking", ["kind": .string("expense"), "title": .string("x"), "amount": .string("5")])
                try put(inbox, "add_booking", ["kind": .string("expense"), "title": .string("x"), "amount": .number(5), "account": .string("Gibt es nicht")])
                try put(inbox, "add_booking", ["kind": .string("expense"), "title": .string("x"), "amount": .number(5), "date": .string("2026-02-31")])
                let result = run(inbox, store)
                #expect(result.refused == 6 && result.applied == 0)
                #expect(all(store, LedgerEntry.self).isEmpty)
                #expect(UltronDoneStore.results.allSatisfy { !$0.ok && !$0.message.isEmpty })
            }
        }

        @Test func aBookingCanBeChangedAndDeleted() async throws {
            try await withTestStore { store in
                let giro = setup(store)
                let booking = LedgerEntry(date: now, title: "Kino", amountCents: -1_000, kind: .expense, accountID: giro.id)
                store.context.insert(booking)
                try store.context.save()
                let inbox = MemoryInbox()
                try put(inbox, "change_booking", ["id": .string(booking.id.uuidString), "title": .string("Theater"), "amount": .number(25.5)])
                #expect(run(inbox, store).applied == 1)
                #expect(booking.title == "Theater" && booking.amountCents == -2_550)
                try put(inbox, "change_booking", ["id": .string(booking.id.uuidString)])
                #expect(run(inbox, store).refused == 1)
                try put(inbox, "delete_booking", ["id": .string(booking.id.uuidString)])
                #expect(run(inbox, store).applied == 1)
                #expect(all(store, LedgerEntry.self).isEmpty)
            }
        }

        @Test func aRecordThatIsGoneIsRefused() async throws {
            try await withTestStore { store in
                _ = setup(store)
                let inbox = MemoryInbox()
                let gone = UUID().uuidString
                for action in ["change_booking", "delete_booking", "check_challenge"] {
                    try put(inbox, action, ["id": .string(gone), "title": .string("x")])
                }
                try put(inbox, "mark_shopping", ["id": .string(gone), "bought": .bool(true)])
                try put(inbox, "settle_debt", ["id": .string(gone), "settled": .bool(true)])
                #expect(run(inbox, store).refused == 5)
                #expect(UltronDoneStore.results.allSatisfy { !$0.ok })
            }
        }

        @Test func anIdIsOnlyEverHandledOnce() async throws {
            try await withTestStore { store in
                _ = setup(store)
                let inbox = MemoryInbox()
                let id = UUID().uuidString
                let data: [String: JSONValue] = ["kind": .string("expense"), "title": .string("Doppelt"), "amount": .number(9)]
                try put(inbox, "add_booking", data, id: id)
                #expect(run(inbox, store).applied == 1)
                try put(inbox, "add_booking", data, id: id)
                let again = run(inbox, store)
                #expect(again.applied == 0 && again.refused == 0)
                #expect(all(store, LedgerEntry.self).count == 1)
                #expect(inbox.stored.isEmpty)
            }
        }

        @Test func aCrashBetweenTheSaveAndTheDeleteNeverBooksTwice() async throws {
            try await withTestStore { store in
                _ = setup(store)
                let inbox = MemoryInbox()
                let id = UUID().uuidString
                // The id was remembered and the booking saved, but the file was not deleted yet.
                UltronDoneStore.markHandled(id, now: now)
                try put(inbox, "add_booking", ["kind": .string("expense"), "title": .string("Absturz"), "amount": .number(9)], id: id)
                run(inbox, store)
                #expect(all(store, LedgerEntry.self).isEmpty)
                #expect(inbox.stored.isEmpty)
            }
        }

        @Test func anEntryOlderThan30DaysIsRefused() async throws {
            try await withTestStore { store in
                _ = setup(store)
                let inbox = MemoryInbox()
                let data: [String: JSONValue] = ["kind": .string("expense"), "title": .string("Alt"), "amount": .number(9)]
                try put(inbox, "add_booking", data, created: days(-31, after: now))
                try put(inbox, "add_booking", data, created: days(-29, after: now))
                let result = run(inbox, store)
                #expect(result.refused == 1 && result.applied == 1)
                #expect(all(store, LedgerEntry.self).count == 1)
            }
        }

        @Test func nothingIsEnteredWithoutThePermissionAndTheArea() async throws {
            try await withTestStore { store in
                _ = setup(store)
                let inbox = MemoryInbox()
                let data: [String: JSONValue] = ["kind": .string("expense"), "title": .string("x"), "amount": .number(9)]
                try put(inbox, "add_booking", data)
                #expect(run(inbox, store, writing: false).refused == 1)
                try put(inbox, "add_booking", data)
                #expect(run(inbox, store, areas: [.shopping]).refused == 1)
                try put(inbox, "no_such_action", [:])
                #expect(run(inbox, store).refused == 1)
                #expect(all(store, LedgerEntry.self).isEmpty)
            }
        }

        @Test func aFileThatCannotBeOpenedStaysInTheFolder() async throws {
            try await withTestStore { store in
                _ = setup(store)
                let inbox = MemoryInbox()
                inbox.stored["kaputt.box"] = Data([1, 2, 3])
                let entry = UltronEntry(id: "fremd", created: Int(now.timeIntervalSince1970), action: "add_shopping", data: ["title": .string("x")])
                inbox.stored["fremd.box"] = try UltronFiles.seal(entry, code: "BCDEFGHJKLMNPQRSTUVWXYZ234")
                let result = run(inbox, store)
                #expect(result.unreadable == 2 && result.applied == 0)
                #expect(inbox.stored.count == 2)
                #expect(UltronDoneStore.results.isEmpty)
            }
        }

        @Test func shoppingItemsCanBeAddedAndMarked() async throws {
            try await withTestStore { store in
                let inbox = MemoryInbox()
                try put(inbox, "add_shopping", ["title": .string("Milch"), "price": .number(1.19), "group": .string("Rewe")])
                #expect(run(inbox, store).applied == 1)
                let item = try #require(all(store, ShoppingItem.self).first)
                #expect(item.name == "Milch" && item.amountCents == 119 && item.groupName == "Rewe" && !item.isPurchased)
                try put(inbox, "mark_shopping", ["id": .string(item.id.uuidString), "bought": .bool(true)])
                #expect(run(inbox, store).applied == 1)
                #expect(item.isPurchased)
                try put(inbox, "mark_shopping", ["id": .string(item.id.uuidString)])
                #expect(run(inbox, store).refused == 1)
            }
        }

        @Test func debtsMapPersonNumbersBackToTheRealName() async throws {
            try await withTestStore { store in
                store.context.insert(DebtEntry(contactName: "Anna", title: "Kino", amountCents: 500, direction: .owedToMe, date: now))
                try store.context.save()
                let label = UltronPeople.label(for: "Anna")
                let inbox = MemoryInbox()
                try put(inbox, "add_debt", ["person": .string(label), "title": .string("Pizza"), "amount": .number(8.5), "direction": .string("i_owe")])
                try put(inbox, "add_debt", ["person": .string("Ben"), "title": .string("Bier"), "amount": .number(4), "direction": .string("owed_to_me")])
                try put(inbox, "add_debt", ["person": .string("Ben"), "title": .string("x"), "amount": .number(4), "direction": .string("quer")])
                let result = run(inbox, store)
                #expect(result.applied == 2 && result.refused == 1)
                let debts = all(store, DebtEntry.self)
                #expect(debts.first { $0.title == "Pizza" }?.contactName == "Anna")
                #expect(debts.first { $0.title == "Pizza" }?.direction == .iOwe)
                #expect(debts.first { $0.title == "Bier" }?.contactName == "Ben")
                let anna = try #require(debts.first { $0.title == "Kino" })
                try put(inbox, "settle_debt", ["id": .string(anna.id.uuidString), "settled": .bool(true)])
                #expect(run(inbox, store).applied == 1)
                #expect(anna.isSettled)
                // The answer for Ultron holds no real name.
                #expect(UltronDoneStore.results.allSatisfy { !$0.message.contains("Anna") })
            }
        }

        @Test func challengesCanBeAddedAndCheckedOff() async throws {
            try await withTestStore { store in
                let inbox = MemoryInbox()
                try put(inbox, "add_challenge", ["title": .string("Dehnen"), "recurrence": .string("weekly"), "weekdays": .string("2,4"), "coins": .number(7), "category": .string("habit")])
                try put(inbox, "add_challenge", ["title": .string("Steuer"), "date": .string("2026-07-20")])
                try put(inbox, "add_challenge", ["title": .string("Schlecht"), "recurrence": .string("hourly")])
                try put(inbox, "add_challenge", ["title": .string("Schlecht"), "weekdays": .string("9"), "recurrence": .string("weekly")])
                let result = run(inbox, store)
                #expect(result.applied == 2 && result.refused == 2)
                let weekly = try #require(all(store, ChallengeItem.self).first { $0.title == "Dehnen" })
                #expect(weekly.recurrence == .weekly && weekly.weekdaySet == [2, 4] && weekly.rewardCoins == 7 && weekly.category == .habit)
                let once = try #require(all(store, ChallengeItem.self).first { $0.title == "Steuer" })
                #expect(once.recurrence == .none && once.startDate != nil)
                try put(inbox, "check_challenge", ["id": .string(once.id.uuidString)])
                #expect(run(inbox, store).applied == 1)
                #expect(ChallengeService.isCompleted(once, on: now, completions: all(store, ChallengeCompletion.self)))
                try put(inbox, "check_challenge", ["id": .string(once.id.uuidString)])
                #expect(run(inbox, store).applied == 1)
                #expect(all(store, ChallengeCompletion.self).count == 1)
            }
        }

        @Test func everyAppliedEntryLeavesOneNoticeWithUndoOnlyForNewRecords() async throws {
            try await withTestStore { store in
                let giro = setup(store)
                let booking = LedgerEntry(date: now, title: "Kino", amountCents: -1_000, kind: .expense, accountID: giro.id)
                store.context.insert(booking)
                try store.context.save()
                let inbox = MemoryInbox()
                try put(inbox, "add_booking", ["kind": .string("expense"), "title": .string("REWE"), "amount": .number(12.5)])
                try put(inbox, "change_booking", ["id": .string(booking.id.uuidString), "title": .string("Theater")])
                try put(inbox, "add_shopping", ["title": .string("Milch")])
                try put(inbox, "add_booking", ["kind": .string("expense"), "title": .string("x"), "amount": .number(-1)])
                run(inbox, store)
                let notices = UltronNoticeStore.pending
                #expect(notices.count == 3)
                #expect(notices.filter { $0.undo != nil }.count == 2)
                #expect(notices.first { $0.message.contains("Theater") }?.undo == nil)
                #expect(UltronNoticeStore.title == Strings.General.ultronNoticeTitle)
            }
        }

        @Test func aLockedFinanceAreaShowsNoAmounts() async throws {
            try await withTestStore { store in
                _ = setup(store)
                let inbox = MemoryInbox()
                try put(inbox, "add_booking", ["kind": .string("expense"), "title": .string("REWE"), "amount": .number(12.5)])
                try put(inbox, "add_debt", ["person": .string("Ben"), "title": .string("Bier"), "amount": .number(4), "direction": .string("i_owe")])
                try put(inbox, "add_shopping", ["title": .string("Milch"), "price": .number(1.19)])
                run(inbox, store)
                for notice in UltronNoticeStore.pending {
                    let hidden = notice.text(locked: true)
                    #expect(!hidden.contains("12,50") && !hidden.contains("4,00") && !hidden.contains("12.50"))
                }
                let booking = try #require(UltronNoticeStore.pending.first { $0.message.contains("REWE") })
                #expect(booking.message.contains("12") && booking.text(locked: true).contains(UltronNotice.hiddenAmount))
                #expect(booking.text(locked: false) == booking.message)
                let shopping = try #require(UltronNoticeStore.pending.first { $0.message.contains("Milch") })
                #expect(shopping.text(locked: true) == shopping.message)
            }
        }

        @Test func undoDeletesTheNewRecordsAndClosesTheNotice() async throws {
            try await withTestStore { store in
                _ = setup(store)
                let inbox = MemoryInbox()
                try put(inbox, "add_booking", ["kind": .string("expense"), "title": .string("REWE"), "amount": .number(12.5)])
                try put(inbox, "add_challenge", ["title": .string("Dehnen"), "recurrence": .string("daily")])
                try put(inbox, "add_shopping", ["title": .string("Milch")])
                try put(inbox, "add_debt", ["person": .string("Ben"), "title": .string("Bier"), "amount": .number(4), "direction": .string("i_owe")])
                run(inbox, store)
                #expect(UltronNoticeStore.pending.count == 4)
                for notice in UltronNoticeStore.pending {
                    #expect(UltronNoticeStore.undo(notice.id, context: store.context))
                }
                #expect(UltronNoticeStore.pending.isEmpty)
                #expect(all(store, LedgerEntry.self).isEmpty)
                #expect(all(store, ChallengeItem.self).isEmpty)
                #expect(all(store, ShoppingItem.self).isEmpty)
                #expect(all(store, DebtEntry.self).isEmpty)
            }
        }

        @Test func undoOfAGoneRecordOrANoticeWithoutUndoDeletesNothing() async throws {
            try await withTestStore { store in
                _ = setup(store)
                let inbox = MemoryInbox()
                try put(inbox, "add_shopping", ["title": .string("Milch")])
                try put(inbox, "add_shopping", ["title": .string("Brot")])
                run(inbox, store)
                let notices = UltronNoticeStore.pending
                let first = try #require(all(store, ShoppingItem.self).first { $0.name == "Milch" })
                store.context.delete(first)
                try store.context.save()
                let milk = try #require(notices.first { $0.message.contains("Milch") })
                #expect(!UltronNoticeStore.undo(milk.id, context: store.context))
                #expect(!UltronNoticeStore.undo("unbekannt", context: store.context))
                #expect(all(store, ShoppingItem.self).count == 1)
                UltronNoticeStore.dismissAll()
                #expect(UltronNoticeStore.pending.isEmpty)
            }
        }

        @Test func onlyTheLast20NoticesAreKept() async throws {
            try await withTestStore { _ in
                for index in 0..<25 {
                    UltronNoticeStore.add(UltronNotice(id: "n\(index)", message: "m", lockedMessage: nil, undo: nil, created: now))
                }
                #expect(UltronNoticeStore.pending.count == 20 && UltronNoticeStore.pending.first?.id == "n5")
                UltronNoticeStore.dismiss("n5")
                #expect(UltronNoticeStore.pending.count == 19)
            }
        }

        @Test func deletingAChallengeRemovesItsCompletions() async throws {
            try await withTestStore { store in
                let inbox = MemoryInbox()
                try put(inbox, "add_challenge", ["title": .string("Steuer"), "date": .string("2026-07-15")])
                run(inbox, store)
                let challenge = try #require(all(store, ChallengeItem.self).first)
                try put(inbox, "check_challenge", ["id": .string(challenge.id.uuidString)])
                run(inbox, store)
                #expect(all(store, ChallengeCompletion.self).count == 1)
                ChallengeDeletion.delete(challenge, context: store.context)
                #expect(all(store, ChallengeItem.self).isEmpty && all(store, ChallengeCompletion.self).isEmpty)
            }
        }
    }
}
