import Foundation
import LififyChallenges
import LififyCore
import LififyHealth
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The settings and the write of `Lifify.box`.
    @Suite("Ultron writer")
    @MainActor
    struct UltronWriterTests {
        private let code = "ABCDEFGHJKLMNPQRSTUVWXYZ23"

        /// Connects with a temporary folder and cleans up afterwards.
        private func connected(_ body: (URL, TestStore) async throws -> Void) async throws {
            try await withTestStore { store in
                let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ultron-\(UUID().uuidString)", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try UltronFolder.choose(folder)
                #expect(UltronSettings.setCode(UltronCode.display(code)))
                UltronWriter.resetThrottle()
                defer {
                    UltronSettings.disconnect()
                    try? FileManager.default.removeItem(at: folder)
                }
                try await body(folder, store)
            }
        }

        private func box(_ folder: URL) throws -> UltronState {
            try UltronFiles.openState(Data(contentsOf: folder.appendingPathComponent("Lifify.box")), code: code)
        }

        @Test func theSettingsStartWithEverythingOff() async throws {
            try await withTestStore { _ in
                #expect(UltronSettings.enabledAreas.isEmpty)
                #expect(!UltronSettings.allowsWriting)
                #expect(!UltronSettings.isConnected)
                #expect(UltronSettings.lastWritten == nil)
            }
        }

        @Test func aTypedCodeIsCleanedAndABadOneIsRefused() async throws {
            try await withTestStore { _ in
                defer { UltronSettings.disconnect() }
                #expect(!UltronSettings.setCode("ABC"))
                #expect(UltronSettings.code == nil)
                #expect(UltronSettings.setCode(" abcde-fghjk lmnpq-rstuv-wxyz2-3 "))
                #expect(UltronSettings.code == code)
                #expect(UltronSettings.displayCode == "ABCDE-FGHJK-LMNPQ-RSTUV-WXYZ2-3")
            }
        }

        @Test func theStateIsWrittenEncryptedAndOnlyWithSwitchedOnAreas() async throws {
            try await connected { folder, store in
                store.context.insert(Account(name: "Giro", isMain: true))
                try store.context.save()
                #expect(!UltronWriter.write(context: store.context, workouts: []))
                #expect(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("Lifify.box").path))
                UltronSettings.set(.accounts, enabled: true)
                #expect(UltronWriter.write(context: store.context, workouts: []))
                let state = try box(folder)
                #expect(Set(state.areas.keys) == ["accounts"])
                #expect(state.actions.isEmpty)
                #expect(abs(state.written - Int(Date().timeIntervalSince1970)) < 5)
                #expect(UltronSettings.lastWritten != nil && UltronSettings.lastError == nil)
                #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["Lifify.box"])
                let raw = try Data(contentsOf: folder.appendingPathComponent("Lifify.box"))
                #expect(!String(decoding: raw, as: UTF8.self).contains("Giro"))
            }
        }

        @Test func switchingOffTheLastAreaRemovesTheFile() async throws {
            try await connected { folder, store in
                let file = folder.appendingPathComponent("Lifify.box")
                UltronSettings.set(.shopping, enabled: true)
                UltronSettings.set(.accounts, enabled: true)
                UltronWriter.writeAfterSettingsChange(context: store.context, workouts: [])
                let both = try box(folder).areas.keys
                #expect(Set(both) == ["shopping", "accounts"])
                UltronSettings.set(.accounts, enabled: false)
                UltronWriter.writeAfterSettingsChange(context: store.context, workouts: [])
                let one = try box(folder).areas.keys
                #expect(Set(one) == ["shopping"])
                UltronSettings.set(.shopping, enabled: false)
                UltronWriter.writeAfterSettingsChange(context: store.context, workouts: [])
                #expect(!FileManager.default.fileExists(atPath: file.path))
                #expect(UltronSettings.lastWritten == nil && UltronSettings.lastError == nil)
            }
        }

        @Test func onlyConfirmedMealsGoIntoTheFile() async throws {
            try await connected { folder, store in
                MealLog.reset()
                defer { MealLog.reset() }
                let today = NutritionPlan.dayKey(FinanceClock.now)
                MealLog.upsert(MealRecord(dayKey: today, title: "Apfel", source: .manual, status: .confirmed))
                MealLog.upsert(MealRecord(dayKey: today, title: "Entwurf", source: .photo, status: .draft))
                let unreadable = StoredMeal(MealRecord(dayKey: today, title: "Unlesbar", source: .manual, status: .confirmed))
                unreadable.statusRaw = "?"
                let side = try #require(LififyDatabase.sideContext)
                side.insert(unreadable)
                try side.save()
                MealLog.clearCache()
                #expect(MealLog.all().count == 3)
                UltronSettings.set(.meals, enabled: true)
                #expect(UltronWriter.write(context: store.context, workouts: []))
                let rows = try box(folder).areas["meals"]?.rows ?? []
                #expect(rows.compactMap { $0["title"] } == [.string("Apfel")])
            }
        }

        @Test func theWritingSwitchOpensTheActions() async throws {
            try await connected { folder, store in
                store.context.insert(Account(name: "Giro", isMain: true))
                try store.context.save()
                UltronSettings.set(.bookings, enabled: true)
                UltronWriter.write(context: store.context, workouts: [])
                #expect(try box(folder).actions.isEmpty)
                UltronSettings.allowsWriting = true
                UltronWriter.write(context: store.context, workouts: [])
                #expect(try box(folder).actions.keys.contains("add_booking"))
            }
        }

        @Test func theLastResultsGoIntoTheFile() async throws {
            try await connected { folder, store in
                UltronSettings.set(.shopping, enabled: true)
                for number in 1...55 { UltronDoneStore.record(UltronDone(id: "u\(number)", ok: true, message: "ok")) }
                UltronWriter.write(context: store.context, workouts: [])
                let done = try box(folder).done
                #expect(done.count == 50 && done.last?.id == "u55" && done.first?.id == "u6")
            }
        }

        @Test func aShortUpdateKeepsTheStepsOfTheLastFullWrite() async throws {
            try await connected { folder, store in
                UltronSettings.set(.steps, enabled: true)
                let day = date(2026, 12, 19)
                UltronWriter.write(context: store.context, workouts: [], steps: [HealthDayValue(date: day, value: 8_000)])
                UltronWriter.write(context: store.context, workouts: [])
                let rows = try box(folder).areas["steps"]?.rows ?? []
                #expect(rows.count == 1 && rows.first?["steps"] == .number(8_000))
            }
        }

        @Test func aBackgroundBookingUpdatesAtMostEveryHalfMinute() async throws {
            try await connected { _, store in
                UltronSettings.set(.shopping, enabled: true)
                let start = Date()
                #expect(UltronWriter.refreshAfterBackgroundBooking(context: store.context, now: start))
                #expect(!UltronWriter.refreshAfterBackgroundBooking(context: store.context, now: start.addingTimeInterval(5)))
                #expect(UltronWriter.refreshAfterBackgroundBooking(context: store.context, now: start.addingTimeInterval(31)))
            }
        }

        @Test func aMissingFolderIsReportedAndNothingElseBreaks() async throws {
            try await connected { folder, store in
                UltronSettings.set(.shopping, enabled: true)
                try FileManager.default.removeItem(at: folder)
                #expect(!UltronWriter.write(context: store.context, workouts: []))
                #expect(UltronSettings.lastError != nil)
            }
        }

        @Test func disconnectingRemovesTheFileTheCodeAndTheFolder() async throws {
            try await withTestStore { store in
                let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ultron-\(UUID().uuidString)", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                defer { try? FileManager.default.removeItem(at: folder) }
                try UltronFolder.choose(folder)
                UltronSettings.setCode(code)
                UltronSettings.set(.shopping, enabled: true)
                UltronWriter.write(context: store.context, workouts: [])
                #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent("Lifify.box").path))
                UltronSettings.disconnect()
                #expect(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("Lifify.box").path))
                #expect(UltronSettings.code == nil && !UltronFolder.isChosen && UltronSettings.lastWritten == nil)
                #expect(UltronSettings.enabledAreas == [.shopping])
            }
        }

        @Test func theUltronKeysStayOutOfBackups() async throws {
            try await withTestStore { store in
                for key in [UltronSettings.folderKey, UltronSettings.areasKey, UltronSettings.writingKey, UltronSettings.lastWrittenKey,
                            UltronSettings.stepsCacheKey, UltronDoneStore.resultsKey, UltronDoneStore.handledKey, UltronPeople.storageKey,
                            UltronNoticeStore.key, UltronSettings.unreadableKey] {
                    store.defaults.set("x", forKey: key)
                    #expect(!BackupDefaults.belongs(key, to: .all))
                }
            }
        }

        @Test func handledIdsAreKeptForSixtyDays() async throws {
            try await withTestStore { _ in
                let now = date(2026, 12, 20)
                UltronDoneStore.markHandled("old", now: days(-61, after: now))
                UltronDoneStore.markHandled("new", now: now)
                #expect(UltronDoneStore.isHandled("new") && !UltronDoneStore.isHandled("old"))
            }
        }
    }
}
