import Foundation
import LififyCore
import LififyHealth
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The weekly meal plan and its shopping list.
    @Suite("Meal plan")
    @MainActor
    struct MealPlanTests {
        @Test func ingredientsAreMergedIgnoringCaseAndCounted() {
            let meals = [
                PlannedMeal(dayKey: "2026-03-02", title: "Porridge", ingredients: ["Haferflocken", "Milch", " "]),
                PlannedMeal(dayKey: "2026-03-03", title: "Pfannkuchen", ingredients: ["milch", "Eier"])
            ]
            #expect(meals[0].ingredients == ["Haferflocken", "Milch"])
            #expect(MealPlanShopping.ingredients(of: meals) == ["Haferflocken", "Milch (2×)", "Eier"])
        }

        @Test func addingToTheShoppingListSkipsOpenEntries() async throws {
            try await withTestStore { store in
                store.context.insert(ShoppingItem(name: "Eier"))
                store.context.insert(ShoppingItem(name: "Haferflocken", isPurchased: true))
                try store.context.save()
                let meals = [PlannedMeal(dayKey: "2026-03-02", title: "Frühstück", ingredients: ["Haferflocken", "Eier", "Honig"])]
                let added = MealPlanShopping.addToShoppingList(meals, group: "Wochenplan", context: store.context)
                #expect(added == 2)
                let names = try store.context.fetch(FetchDescriptor<ShoppingItem>()).filter { $0.groupName == "Wochenplan" }.map(\.name).sorted()
                #expect(names == ["Haferflocken", "Honig"])
                #expect(MealPlanShopping.addToShoppingList(meals, group: "Wochenplan", context: store.context) == 0)
            }
        }

        @Test func theWeekHasSevenDaysAndThePlanSurvivesAHealthBackup() async throws {
            try await withTestStore { store in
                let days = MealPlanStore.weekDays(of: date(2026, 3, 4))
                #expect(days.count == 7)
                #expect(days.contains("2026-03-04"))
                let meal = PlannedMeal(dayKey: "2026-03-04", title: "Curry", ingredients: ["Reis", "Kokosmilch"])
                MealPlanStore.save(meal)
                MealPlanStore.save(PlannedMeal(dayKey: "2026-04-20", title: "Später"))
                #expect(MealPlanStore.meals(on: days) == [meal])
                let snapshot = try WorkoutStore(fileURL: WorkoutStore.defaultFileURL()).exportSnapshotData()
                let data = try BackupService.exportAll(context: store.context, scope: .training, workoutSnapshot: snapshot)
                MealPlanStore.reset()
                try BackupService.restore(data: data, into: store.context)
                #expect(MealPlanStore.all().map(\.title) == ["Curry", "Später"])
                #expect(MealPlanStore.meals(on: days).first?.ingredients == ["Reis", "Kokosmilch"])
            }
        }
    }
}
