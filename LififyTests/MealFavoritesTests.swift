import Foundation
import LififyChallenges
import LififyCore
import LififyHealth
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Legacy favorites stay in old stores and survive a Health backup; fast food is charged per entry.
    @Suite("Meal favorites")
    @MainActor
    struct MealFavoritesTests {
        @Test func aFastFoodMealIsCharged() async throws {
            try await withTestStore { store in
                MealLog.upsert(MealRecord(
                    dayKey: NutritionPlan.dayKey(.now), title: "Burger", source: .manual, status: .confirmed,
                    nutrients: [Nutrient.calories.rawValue: 640], kind: .fastFood
                ))
                NutritionLedger.settle(context: store.context, sessions: [])
                try #expect(store.wallet() == -MealScore.fastFoodPrice)
            }
        }

        @Test func favoritesSurviveAHealthBackup() async throws {
            try await withTestStore { store in
                MealFavorites.restore(json: #"[{"id":"reis","title":"Reis","nutrients":{"calories":300},"kindRaw":"balanced"}]"#)
                let data = try BackupService.exportData(
                    accounts: [], entries: [], splits: [], fixedCosts: [], variableBudgets: [], pools: [],
                    forecasts: [], shopping: [], debts: [], groups: [], lines: [], holdings: [],
                    calendarEvents: [], challenges: [], completions: [], challengeGroups: [],
                    coinTransactions: [], rewards: [], purchases: [], bucketItems: [],
                    scope: .training,
                    workoutSnapshot: WorkoutStore(fileURL: WorkoutStore.defaultFileURL()).exportSnapshotData()
                )
                try BackupService.deleteHealthData(from: store.context)
                #expect(MealFavorites.all().isEmpty)
                try BackupService.restore(data: data, into: store.context)
                #expect(MealFavorites.all().map(\.title) == ["Reis"])
            }
        }
    }
}
