import Foundation
import LififyCore
import LififyHealth
import SwiftData

/// Loads the Yummai diary when the app opens and updates what depends on the meals.
@MainActor
enum YummaiSyncService {
    /// Runs one sync when a Yummai key is stored. Without a key nothing happens and nothing is sent.
    ///
    /// After a change the calorie challenge and the day rewards are settled again. The meals are read
    /// from `MealLog`, so day totals follow by themselves; the caller refreshes the widgets afterwards.
    ///
    /// - Returns: What the sync did, or nil when no key is stored.
    @discardableResult
    static func syncIfConfigured(
        context: ModelContext,
        sessions: [WorkoutSession],
        client: any YummaiFetching = YummaiClient()
    ) async -> YummaiSyncResult? {
        guard YummaiKey.isStored else { return nil }
        let result = await YummaiSync.run(client: client)
        if result.changed {
            NutritionLedger.settle(context: context, sessions: sessions)
        }
        return result
    }
}
