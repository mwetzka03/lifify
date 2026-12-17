import Foundation
import LififyCore
import UserNotifications

/// Announces the end of a rest while the app is in the background or the phone is locked.
///
/// A suspended app cannot run its own timer, so the end of each rest is handed to the system as
/// a local notification with the chime as its sound. The open app suppresses it and plays the
/// chime itself (`NotificationCenterDelegate.silentInForegroundKey`).
public enum RestTimerAlert {
    /// One identifier for every rest, so a new rest replaces the pending one.
    public static let notificationID = "lifify.restTimer"
    /// How late the open app may still play the chime; later, the notification already rang.
    public static let inAppGrace: TimeInterval = 2

    /// Schedules the notice for the end of a rest, replacing any earlier one.
    ///
    /// - Parameters:
    ///   - end: When the rest ends.
    ///   - exercise: The exercise whose next set waits, named in the text.
    public static func schedule(endsAt end: Date, exercise: String) {
        let delay = end.timeIntervalSinceNow
        guard delay > 0 else { return cancel() }
        let content = UNMutableNotificationContent()
        content.title = NoticeVoice.pick(Strings.Health.restOverTitles, seed: end.timeIntervalSince1970.description)
        content.body = Strings.Health.restOverBody(exercise)
        content.sound = notificationSound()
        content.interruptionLevel = .timeSensitive
        content.userInfo = [NotificationCenterDelegate.silentInForegroundKey: true]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
        let request = UNNotificationRequest(identifier: notificationID, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }

    /// Removes the pending and the delivered notice of a rest that ended or was undone.
    public static func cancel() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [notificationID])
        center.removeDeliveredNotifications(withIdentifiers: [notificationID])
    }

    /// Whether the open app should still play the chime itself at a given moment.
    public static func shouldChimeInApp(end: Date, now: Date = .now) -> Bool {
        now.timeIntervalSince(end) <= inAppGrace
    }

    /// The chosen chime as notification sound, or the default sound when it cannot be copied.
    ///
    /// Notifications only play sounds from the app's `Library/Sounds`, so the system tone is
    /// copied there once.
    private static func notificationSound() -> UNNotificationSound {
        let tone = RestChime.selectedTone
        guard let source = RestChime.fileURL(of: tone),
              let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first
        else { return .default }
        let folder = library.appendingPathComponent("Sounds", isDirectory: true)
        let name = "rest-chime-\(tone.id).caf"
        let target = folder.appendingPathComponent(name)
        if !FileManager.default.fileExists(atPath: target.path) {
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try FileManager.default.copyItem(at: source, to: target)
            } catch {
                return .default
            }
        }
        return UNNotificationSound(named: UNNotificationSoundName(name))
    }
}
