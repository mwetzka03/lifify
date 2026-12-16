import Foundation
import LififyCore

/// The caption line of a challenge row: priority first, then repetition and minutes.
public enum ChallengeRowCaption {
    /// Builds the caption, such as "Hoch · Wöchentlich - 30 Minuten" or "Mittel" for a one-time challenge.
    ///
    /// The priority always leads. A one-time challenge has no repetition text, so only its minutes
    /// follow the priority. Repetition and minutes are joined by " - " as before.
    ///
    /// - Parameters:
    ///   - priority: The challenge's priority, shown first.
    ///   - recurrence: The repetition text, or `nil` for a one-time challenge.
    ///   - minutes: The estimated duration; zero or `nil` is left out.
    /// - Returns: The full caption line.
    public static func text(priority: ChallengePriority, recurrence: String?, minutes: Int?) -> String {
        let schedule = scheduleText(recurrence: recurrence, minutes: minutes)
        guard let schedule else { return priority.label }
        return "\(priority.label) · \(schedule)"
    }

    /// The repetition and the minutes, or `nil` when there is neither.
    private static func scheduleText(recurrence: String?, minutes: Int?) -> String? {
        let duration = minutes.flatMap { $0 > 0 ? Strings.General.minutes($0) : nil }
        switch (recurrence, duration) {
        case let (recurrence?, duration?): return "\(recurrence) - \(duration)"
        case let (recurrence?, nil): return recurrence
        case let (nil, duration?): return duration
        case (nil, nil): return nil
        }
    }
}
