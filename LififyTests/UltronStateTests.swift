import Foundation
import LififyChallenges
import LififyCore
import LififyFinance
import LififyHealth
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The state Lifify leaves for Ultron: what is in it and what never is.
    @Suite("Ultron state")
    @MainActor
    struct UltronStateTests {
        private let now = date(2026, 12, 20)

        private func build(_ store: TestStore, _ areas: Set<UltronAreaName>, writing: Bool = false) -> UltronState {
            let input = UltronBuildInput(enabled: areas, allowsWriting: writing, written: 1_798_300_000, now: now)
            return UltronStateBuilder(context: store.context, input: input).build()
        }

        private func text(_ state: UltronState) throws -> String {
            String(decoding: try UltronFiles.json(state), as: UTF8.self)
        }

        private func rows(_ state: UltronState, _ area: UltronAreaName) -> [[String: JSONValue]] {
            state.areas[area.rawValue]?.rows ?? []
        }

        @Test func noNoteNoNameAndNoIBANReachesTheFile() async throws {
            try await withTestStore { store in
                let account = Account(name: "Giro", isMain: true, iban: "DE89370400440532013000")
                store.context.insert(account)
                store.context.insert(LedgerEntry(
                    date: now, title: "Miete an Anna DE89 3704 0044 0532 0130 00", notes: "geheime Notiz",
                    amountCents: -50_000, kind: .expense, accountID: account.id
                ))
                store.context.insert(DebtEntry(contactName: "Anna", title: "Kino mit Anna", amountCents: 1_200, direction: .owedToMe, date: now))
                try store.context.save()
                let json = try text(build(store, [.bookings, .accounts, .debts]))
                for forbidden in ["geheime Notiz", "Anna", "anna", "DE89", "0532", "\"notes\"", "iban"] {
                    #expect(!json.contains(forbidden), "\(forbidden) must not be in the file")
                }
                #expect(json.contains("[IBAN]"))
                #expect(json.contains("Person 1"))
            }
        }

        @Test func aSwitchedOffAreaIsMissingAndNothingIsNull() async throws {
            try await withTestStore { store in
                store.context.insert(Account(name: "Giro", isMain: true))
                store.context.insert(DebtEntry(contactName: "Bea", title: "x", amountCents: 100, direction: .iOwe, date: now))
                try store.context.save()
                let state = build(store, [.bookings])
                #expect(Set(state.areas.keys) == ["bookings"])
                #expect(!(try text(state)).contains("null"))
            }
        }

        private func meal(_ title: String, source: MealSource, calories: Double) -> MealRecord {
            MealRecord(
                dayKey: NutritionPlan.dayKey(now), title: title, source: source, status: .confirmed,
                nutrients: ["calories": calories, "protein": 20], yummaiID: source == .yummai ? "y-\(title)" : nil
            )
        }

        @Test func yummaiAndManualMealsStandTogetherInTheFile() async throws {
            try await withTestStore { store in
                MealLog.reset()
                MealLog.upsert(meal("Nudeln", source: .yummai, calories: 640))
                MealLog.upsert(meal("Apfel", source: .manual, calories: 95))
                let meals = rows(build(store, [.meals]), .meals)
                let byTitle = Dictionary(uniqueKeysWithValues: meals.compactMap { row -> (String, [String: JSONValue])? in
                    guard case .string(let title)? = row["title"] else { return nil }
                    return (title, row)
                })
                #expect(Set(byTitle.keys) == ["Nudeln", "Apfel"])
                #expect(byTitle["Nudeln"]?["calories"] == .number(640))
                #expect(byTitle["Apfel"]?["calories"] == .number(95))
                #expect(byTitle["Apfel"]?["protein"] == .number(20))
                MealLog.reset()
            }
        }

        @Test func switchedOffMealsAreMissingFromTheFile() async throws {
            try await withTestStore { store in
                MealLog.reset()
                MealLog.upsert(meal("Apfel", source: .manual, calories: 95))
                let state = build(store, [.bookings])
                #expect(state.areas["meals"] == nil)
                let json = try text(state)
                #expect(!json.contains("Apfel"))
                MealLog.reset()
            }
        }

        @Test func aTransferCarriesMovedAndNoAmountAndCentsAreExact() async throws {
            try await withTestStore { store in
                let giro = Account(name: "Giro", isMain: true)
                let spar = Account(name: "Tagesgeld")
                [giro, spar].forEach(store.context.insert)
                store.context.insert(LedgerEntry(date: now, title: "Rücklage", amountCents: 10_000, kind: .transfer, fromAccountID: giro.id, toAccountID: spar.id))
                store.context.insert(LedgerEntry(date: now, title: "REWE", amountCents: -1_210, kind: .expense, accountID: giro.id))
                store.context.insert(LedgerEntry(date: now, title: "Gehalt", amountCents: 1_999_999, kind: .income, accountID: giro.id))
                store.context.insert(LedgerEntry(date: now, title: "Kleinkram", amountCents: -7, kind: .expense, accountID: giro.id))
                try store.context.save()
                let byTitle = Dictionary(uniqueKeysWithValues: rows(build(store, [.bookings]), .bookings).compactMap { row -> (String, [String: JSONValue])? in
                    guard case .string(let title)? = row["title"] else { return nil }
                    return (title, row)
                })
                #expect(byTitle["Rücklage"]?["amount"] == nil)
                #expect(byTitle["Rücklage"]?["moved"] == .number(100))
                #expect(byTitle["Rücklage"]?["to_account"] == .string("Tagesgeld"))
                #expect(byTitle["REWE"]?["amount"] == .number(-12.1))
                #expect(byTitle["Gehalt"]?["amount"] == .number(19_999.99))
                #expect(byTitle["Kleinkram"]?["amount"] == .number(-0.07))
            }
        }

        @Test func aSplitExpenseKeepsItsSumInOneRowPerShare() async throws {
            try await withTestStore { store in
                let giro = Account(name: "Giro", isMain: true)
                let food = VariableBudget(name: "Lebensmittel", monthlyAmountCents: 40_000)
                let fun = VariableBudget(name: "Freizeit", monthlyAmountCents: 10_000)
                [giro].forEach(store.context.insert)
                [food, fun].forEach(store.context.insert)
                let entry = LedgerEntry(date: now, title: "Markt", amountCents: -3_000, kind: .expense, accountID: giro.id)
                store.context.insert(entry)
                store.context.insert(TransactionSplit(transactionID: entry.id, targetID: food.id, kind: .variableBudget, periodKey: now.monthKey, amountCents: 2_000))
                store.context.insert(TransactionSplit(transactionID: entry.id, targetID: fun.id, kind: .variableBudget, periodKey: now.monthKey, amountCents: 1_000))
                try store.context.save()
                let result = rows(build(store, [.bookings]), .bookings)
                #expect(result.count == 2)
                #expect(result.compactMap { $0["category"] }.count == 2 && result.contains { $0["category"] == .string("Lebensmittel") } && result.contains { $0["category"] == .string("Freizeit") })
                let sum = result.compactMap { row -> Double? in if case .number(let value)? = row["amount"] { value } else { nil } }.reduce(0, +)
                #expect(sum == -30)
            }
        }

        @Test func accountsWithTheSameNameStayApart() async throws {
            try await withTestStore { store in
                let first = Account(name: "Sparen", createdAt: date(2026, 1, 1))
                let second = Account(name: "Sparen", createdAt: date(2026, 2, 1))
                [first, second].forEach(store.context.insert)
                try store.context.save()
                let names = rows(build(store, [.accounts]), .accounts).compactMap { row -> String? in
                    if case .string(let name)? = row["name"] { name } else { nil }
                }
                #expect(names == ["Sparen", "Sparen (2)"])
                #expect(build(store, [.accounts]).areas["accounts"]?.ask == true)
            }
        }

        @Test func aPersonKeepsItsNumber() async throws {
            try await withTestStore { store in
                store.context.insert(DebtEntry(contactName: "Anna", title: "a", amountCents: 100, direction: .owedToMe, date: now))
                store.context.insert(DebtEntry(contactName: "Ben", title: "b", amountCents: 200, direction: .iOwe, date: days(1, after: now)))
                try store.context.save()
                let first = rows(build(store, [.debts]), .debts).map { $0["person"] }
                let again = rows(build(store, [.debts]), .debts).map { $0["person"] }
                #expect(first == [.string("Person 1"), .string("Person 2")])
                #expect(again == first)
                #expect(rows(build(store, [.debts]), .debts).last?["amount"] == .number(-2))
            }
        }

        @Test func anAbstinenceTitleStaysInItsOwnAreaOrIsHidden() async throws {
            try await withTestStore { store in
                let secret = ChallengeItem(title: "Kein Zucker", category: .abstinence, startDate: days(-10, after: now))
                let habit = ChallengeItem(title: "Lesen", startDate: days(-10, after: now))
                store.context.insert(secret)
                store.context.insert(habit)
                store.context.insert(ChallengeCompletion(challengeID: secret.id, date: now, earnedCoins: 5))
                try store.context.save()
                let json = try text(build(store, [.challenges, .challengeHistory]))
                #expect(!json.contains("Kein Zucker"))
                #expect(json.contains("Lesen"))
                #expect(json.contains(Strings.General.ultronAbstinenceTitle))
                #expect(rows(build(store, [.challenges]), .challenges).count == 1)
            }
        }

        @Test func theOverviewHoldsOnlyValuesOfSwitchedOnAreasAndNoBalance() async throws {
            try await withTestStore { store in
                let giro = Account(name: "Giro", isMain: true)
                store.context.insert(giro)
                store.context.insert(LedgerEntry(date: now, title: "x", amountCents: 123_456, kind: .income, accountID: giro.id))
                try store.context.save()
                let quiet = build(store, [.accounts])
                #expect(Set(quiet.overview.keys) == ["app_version"])
                let json = try text(build(store, [.accounts, .budgets, .challenges]))
                #expect(!json.contains("1234.56") || json.contains("\"amount\":1234.56"))
                let withBudget = build(store, [.budgets, .challenges])
                #expect(withBudget.overview["budget_left"] != nil && withBudget.overview["open_challenges_today"] != nil)
                #expect(withBudget.overview["steps_today"] == nil && withBudget.overview["calories_today"] == nil)
            }
        }

        @Test func actionsAreEmptyWithoutWritingAndFollowTheAreas() async throws {
            try await withTestStore { store in
                let giro = Account(name: "Giro", isMain: true)
                store.context.insert(giro)
                try store.context.save()
                #expect(build(store, [.bookings, .challenges]).actions.isEmpty)
                let state = build(store, [.bookings, .challenges], writing: true)
                #expect(Set(state.actions.keys) == ["add_booking", "change_booking", "delete_booking", "add_challenge", "check_challenge"])
                #expect(state.actions["add_booking"]?.fields["account"]?.choices == ["Giro"])
                #expect(state.actions["add_booking"]?.fields["account"]?.names == true)
                #expect(build(store, [.shopping], writing: true).actions.keys.sorted() == ["add_shopping", "mark_shopping"])
            }
        }

        @Test func noAccountMeansNoBookingActions() async throws {
            try await withTestStore { store in
                #expect(build(store, [.bookings], writing: true).actions.isEmpty)
            }
        }

        @Test func theStateFileOpensWithTheCodeAndKeepsEverything() async throws {
            try await withTestStore { store in
                store.context.insert(Account(name: "Giro", isMain: true))
                try store.context.save()
                let state = build(store, [.accounts, .bookings], writing: true)
                let code = UltronCode.generate()
                #expect(try UltronFiles.openState(UltronFiles.seal(state, code: code), code: code) == state)
                #expect(state.written == 1_798_300_000 && state.format == 1)
            }
        }
    }
}
