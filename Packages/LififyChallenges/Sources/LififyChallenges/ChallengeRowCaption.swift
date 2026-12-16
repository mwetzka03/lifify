import Foundation
import LififyCore

/// The caption line of a challenge row: priority, repetition, days, and minutes, each as its own part.
public enum ChallengeRowCaption {
    /// The separator between the parts, such as "Hoch · Wöchentlich · Do · 30 Minuten".
    public static let separator = " · "

    /// The caption as one line, its parts joined by `separator`.
    ///
    /// - Parameters:
    ///   - priority: The challenge's priority, always the first part.
    ///   - recurrence: The repetition parts from `RecurrenceText.parts`, such as "Wöchentlich" and "Do";
    ///     empty for a one-time challenge.
    ///   - minutes: The estimated duration; zero or `nil` is left out.
    /// - Returns: The full caption line.
    public static func text(priority: ChallengePriority, recurrence: [String], minutes: Int?) -> String {
        parts(priority: priority, recurrence: recurrence, minutes: minutes).joined(separator: separator)
    }

    /// The caption split into its parts in display order: priority, repetition parts, then the
    /// duration last. Empty parts are left out, so the result never holds a blank part.
    ///
    /// - Parameters:
    ///   - priority: The challenge's priority.
    ///   - recurrence: The repetition parts; blank entries are ignored.
    ///   - minutes: The estimated duration; zero or `nil` is left out.
    /// - Returns: The parts of the caption, the duration (if any) as the last one.
    public static func parts(priority: ChallengePriority, recurrence: [String], minutes: Int?) -> [String] {
        var parts = [priority.label]
        parts += recurrence.filter { !$0.isEmpty }
        if let minutes, minutes > 0 {
            parts.append(Strings.General.minutes(minutes))
        }
        return parts
    }
}
