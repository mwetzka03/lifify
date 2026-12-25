import Foundation
import LififyChallenges
import LififyCore
import LififyHealth
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Meals are entered, changed, and deleted by hand. Old photo meals keep their data.
    @Suite("Manual meals")
    @MainActor
    struct ManualMealTests {
        private let day = NutritionPlan.dayKey(date(2026, 12, 20))

        private func manual(_ title: String, calories: Double, kind: MealKind = .balanced) -> MealRecord {
            MealRecord(
                dayKey: day, title: title, createdAt: date(2026, 12, 20), source: .manual, status: .confirmed,
                nutrients: [Nutrient.calories.rawValue: calories], kind: kind
            )
        }

        @Test func aMealIsAddedChangedAndDeletedByHand() async throws {
            try await withTestStore { _ in
                var meal = manual("Brot", calories: 300)
                MealLog.upsert(meal)
                #expect(NutritionPlan.rounded(.calories, meals: NutritionPlan.onDay(day, meals: MealLog.all())) == 300)
                meal.title = "Vollkornbrot"
                meal.nutrients[Nutrient.calories.rawValue] = 250
                MealLog.upsert(meal)
                #expect(MealLog.all().map(\.title) == ["Vollkornbrot"])
                #expect(NutritionPlan.rounded(.calories, meals: MealLog.all()) == 250)
                MealLog.remove(id: meal.id)
                #expect(MealLog.all().isEmpty)
            }
        }

        @Test func aStoredMealComesBackFromTheDatabaseAfterAChange() async throws {
            try await withTestStore { store in
                var meal = manual("Suppe", calories: 180)
                MealLog.upsert(meal)
                meal.title = "Gemüsesuppe"
                MealLog.upsert(meal)
                MealLog.clearCache()
                #expect(MealLog.all().map(\.title) == ["Gemüsesuppe"])
                try #expect(store.all(StoredMeal.self).count == 1)
            }
        }

        @Test func deletingAFastFoodMealRefundsItsCharge() async throws {
            try await withTestStore { store in
                store.context.insert(CoinTransaction(title: "Start", amount: 40))
                try store.context.save()
                let meal = manual("Burger", calories: 800, kind: .fastFood)
                MealLog.upsert(meal)
                NutritionLedger.settle(context: store.context, sessions: [])
                try #expect(store.wallet() == 40 - MealScore.fastFoodPrice)
                let stored = try #require(MealLog.all().first)
                NutritionLedger.forget(stored, context: store.context)
                MealLog.remove(id: stored.id)
                try #expect(store.wallet() == 40)
            }
        }

        @Test func anOldPhotoMealKeepsItsFieldsAndStaysEditable() async throws {
            try await withTestStore { _ in
                var old = MealRecord(
                    dayKey: day, title: "Foto", note: "Schätzung", correction: "ohne Soße", createdAt: date(2026, 12, 20),
                    source: .photo, status: .draft, photoName: "alt.jpg", nutrients: [Nutrient.calories.rawValue: 500]
                )
                MealLog.upsert(old)
                MealLog.restore(json: MealLog.exportJSON())
                let loaded = try #require(MealLog.all().first)
                #expect(loaded.photoName == "alt.jpg" && loaded.note == "Schätzung" && loaded.correction == "ohne Soße")
                #expect(loaded.source == .photo && !loaded.isReadOnly)
                old = loaded
                old.status = .confirmed
                old.title = "Reis"
                MealLog.upsert(old)
                let edited = try #require(MealLog.all().first)
                #expect(edited.title == "Reis" && edited.status == .confirmed && edited.photoName == "alt.jpg")
            }
        }
    }
}
