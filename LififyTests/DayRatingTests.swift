import Foundation
import LififyCore
import LififyHealth
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Mood and energy of the evening wrap-up, and when Home offers it.
    @Suite("Day ratings and evening wrap-up")
    @MainActor
    struct DayRatingTests {
        @Test func ratingsStayWithinOneToFiveAndAnEmptyOneRemovesTheDay() async throws {
            try await withTestStore { _ in
                let rating = DayRating(dayKey: "2026-03-04", mood: 7, energy: 4)
                #expect(rating.mood == nil)
                #expect(rating.energy == 4)
                DayRatingStore.set(rating)
                #expect(DayRatingStore.rating(on: "2026-03-04")?.energy == 4)
                DayRatingStore.set(DayRating(dayKey: "2026-03-04", mood: nil, energy: nil))
                #expect(DayRatingStore.rating(on: "2026-03-04") == nil)
            }
        }

        @Test func ratingsSurviveAHealthBackup() async throws {
            try await withTestStore { store in
                DayRatingStore.set(DayRating(dayKey: "2026-03-04", mood: 2, energy: 5))
                DayRatingStore.set(DayRating(dayKey: "2026-03-05", mood: 4, energy: nil))
                let snapshot = try WorkoutStore(fileURL: WorkoutStore.defaultFileURL()).exportSnapshotData()
                let data = try BackupService.exportAll(context: store.context, scope: .training, workoutSnapshot: snapshot)
                DayRatingStore.reset()
                try BackupService.restore(data: data, into: store.context)
                #expect(DayRatingStore.all().count == 2)
                #expect(DayRatingStore.rating(on: "2026-03-04") == DayRating(dayKey: "2026-03-04", mood: 2, energy: 5))
                #expect(DayRatingStore.rating(on: "2026-03-05")?.energy == nil)
            }
        }

        @Test func theWrapUpOpensAtEightAndCoversTheEveningUntilThreeTheNextMorning() {
            let calendar = Calendar.current
            let day = calendar.startOfDay(for: date(2026, 3, 4, 12))
            #expect(EveningWrapUp.targetDay(at: date(2026, 3, 4, 19, 59)) == nil)
            #expect(EveningWrapUp.targetDay(at: date(2026, 3, 4, 20)) == day)
            #expect(EveningWrapUp.targetDay(at: date(2026, 3, 4, 23, 59)) == day)
            #expect(EveningWrapUp.targetDay(at: date(2026, 3, 5, 0, 0)) == day)
            #expect(EveningWrapUp.targetDay(at: date(2026, 3, 5, 2, 59)) == day)
            #expect(EveningWrapUp.targetDay(at: date(2026, 3, 5, 3)) == nil)
            #expect(EveningWrapUp.targetDay(at: date(2026, 3, 5, 12)) == nil)
            #expect(EveningWrapUp.isEvening(date(2026, 3, 5, 1)))
            #expect(!EveningWrapUp.isEvening(date(2026, 3, 4, 18)))
        }

        @Test func aNoticeTimeBeforeEightCountsAsEightAndTheSettingsStayInTheBackup() async throws {
            try await withTestStore { store in
                #expect(EveningWrapUp.clamped(hour: 17, minute: 15) == (20, 0))
                #expect(EveningWrapUp.clamped(hour: 21, minute: 45) == (21, 45))
                store.defaults.set(true, forKey: EveningWrapUp.enabledKey)
                store.defaults.set(17, forKey: EveningWrapUp.hourKey)
                store.defaults.set(15, forKey: EveningWrapUp.minuteKey)
                #expect(EveningWrapUp.clock.hour == 20 && EveningWrapUp.clock.minute == 0)
                // The notice time no longer widens the window: 18:00 stays closed.
                #expect(!EveningWrapUp.isEvening(date(2026, 3, 4, 18)))
                #expect(BackupDefaults.belongs(EveningWrapUp.hourKey, to: .all))
                #expect(!BackupDefaults.belongs(EveningWrapUp.hourKey, to: .finance))
            }
        }
    }
}
