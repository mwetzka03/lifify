import Foundation
import LififyCore
import LififyHealth
import SwiftData
import UIKit

/// Writes `Lifify.box` into the chosen folder.
@MainActor
enum UltronWriter {
    /// The least time between two short updates from a background booking.
    static let minimumGap: TimeInterval = 30
    private static var lastShortUpdate: Date?

    /// Builds the state and writes it. Without a code, a folder, or any switched-on area nothing is written.
    ///
    /// - Parameters:
    ///   - context: The database context.
    ///   - workouts: The training sessions.
    ///   - steps: Steps per day. Nil keeps the ones of the last full write.
    ///   - now: The time used for dates; the file's own time is always real time.
    /// - Returns: Whether the file was written. A failure is kept for the settings.
    @discardableResult
    static func write(context: ModelContext, workouts: [WorkoutSession], steps: [HealthDayValue]? = nil, now: Date = FinanceClock.now) -> Bool {
        guard UltronSettings.isConnected, let code = UltronSettings.code else { return false }
        let enabled = UltronSettings.enabledAreas
        guard !enabled.isEmpty else { return false }
        if let steps { storeSteps(steps) }
        let input = UltronBuildInput(
            enabled: enabled,
            allowsWriting: UltronSettings.allowsWriting,
            workouts: workouts,
            steps: steps ?? cachedSteps(),
            done: UltronDoneStore.results,
            now: now
        )
        do {
            let state = UltronStateBuilder(context: context, input: input).build()
            try UltronFolder.writeState(UltronFiles.seal(state, code: code))
            AppDefaults.store.set(state.written, forKey: UltronSettings.lastWrittenKey)
            AppDefaults.store.removeObject(forKey: UltronSettings.lastErrorKey)
            return true
        } catch {
            AppDefaults.store.set(error.localizedDescription, forKey: UltronSettings.lastErrorKey)
            return false
        }
    }

    /// The write right after a switch in the settings changed. With no area left on, `Lifify.box` is removed,
    /// so no data stays behind in the folder.
    static func writeAfterSettingsChange(context: ModelContext, workouts: [WorkoutSession]) {
        guard UltronSettings.enabledAreas.isEmpty else {
            write(context: context, workouts: workouts)
            return
        }
        UltronFolder.removeState()
        AppDefaults.store.removeObject(forKey: UltronSettings.lastWrittenKey)
        AppDefaults.store.removeObject(forKey: UltronSettings.lastErrorKey)
    }

    /// The write when the app goes to the background: it asks for a little extra time, reads the steps from
    /// Apple Health when they are switched on, and then writes.
    static func writeAtClose(context: ModelContext, workouts: [WorkoutSession]) async {
        guard UltronSettings.isConnected, !UltronSettings.enabledAreas.isEmpty else { return }
        var task = UIBackgroundTaskIdentifier.invalid
        task = UIApplication.shared.beginBackgroundTask(withName: "ultron.write") {
            UIApplication.shared.endBackgroundTask(task)
        }
        defer { UIApplication.shared.endBackgroundTask(task) }
        let steps = UltronSettings.enabledAreas.contains(.steps) ? await AppleHealthSync.summary()?.steps : nil
        write(context: context, workouts: workouts, steps: steps)
    }

    /// A short update after a booking made without the app on screen. Skipped when the last one was just now.
    ///
    /// - Returns: Whether the file was written.
    @discardableResult
    static func refreshAfterBackgroundBooking(context: ModelContext, now: Date = .now) -> Bool {
        if let last = lastShortUpdate, now.timeIntervalSince(last) < minimumGap { return false }
        lastShortUpdate = now
        let sessions = WorkoutStore(fileURL: WorkoutStore.defaultFileURL()).sessions
        return write(context: context, workouts: sessions)
    }

    /// Forgets the time of the last short update, for tests.
    static func resetThrottle() { lastShortUpdate = nil }

    private static func storeSteps(_ steps: [HealthDayValue]) {
        let map = Dictionary(steps.map { (NutritionPlan.dayKey($0.date), Int($0.value.rounded())) }, uniquingKeysWith: { _, last in last })
        AppDefaults.store.set(try? JSONEncoder().encode(map), forKey: UltronSettings.stepsCacheKey)
    }

    private static func cachedSteps() -> [HealthDayValue] {
        guard let data = AppDefaults.store.data(forKey: UltronSettings.stepsCacheKey),
              let map = try? JSONDecoder().decode([String: Int].self, from: data) else { return [] }
        return map.compactMap { key, value in NutritionPlan.date(from: key).map { HealthDayValue(date: $0, value: Double(value)) } }
    }
}
