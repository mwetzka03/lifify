import Foundation
import LififyChallenges
import LififyCore
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The caption line of a challenge row: priority, repetition parts, and the duration last,
    /// every part joined by " · ".
    @Suite("Challenge row caption")
    struct ChallengeRowCaptionTests {
        @Test func weeklyThursdayWithFiveMinutesEndsWithTheDuration() {
            let parts = ChallengeRowCaption.parts(priority: .medium, recurrence: ["Wöchentlich", "Do"], minutes: 5)
            #expect(parts == [ChallengePriority.medium.label, "Wöchentlich", "Do", Strings.General.minutes(5)])
            let line = ChallengeRowCaption.text(priority: .medium, recurrence: ["Wöchentlich", "Do"], minutes: 5)
            #expect(line == "\(ChallengePriority.medium.label) · Wöchentlich · Do · \(Strings.General.minutes(5))")
        }

        @Test func oneTimeChallengeWithDurationShowsPriorityThenMinutes() {
            let line = ChallengeRowCaption.text(priority: .high, recurrence: [], minutes: 10)
            #expect(line == "\(ChallengePriority.high.label) · \(Strings.General.minutes(10))")
        }

        @Test func dailyChallengeWithoutDurationShowsPriorityThenRepetition() {
            let line = ChallengeRowCaption.text(priority: .low, recurrence: ["Täglich"], minutes: nil)
            #expect(line == "\(ChallengePriority.low.label) · Täglich")
        }

        @Test func weeklyChallengeWithSeveralDaysKeepsTheDaysAsOnePartBeforeTheDuration() {
            let parts = ChallengeRowCaption.parts(priority: .high, recurrence: ["Wöchentlich", "Mo, Mi"], minutes: 30)
            #expect(parts == [ChallengePriority.high.label, "Wöchentlich", "Mo, Mi", Strings.General.minutes(30)])
        }

        @Test func zeroMinutesAreLeftOut() {
            let line = ChallengeRowCaption.text(priority: .high, recurrence: ["Täglich"], minutes: 0)
            #expect(line == "\(ChallengePriority.high.label) · Täglich")
        }

        @Test func emptyRecurrencePartsAreDroppedWithoutDoubleSeparators() {
            let line = ChallengeRowCaption.text(priority: .medium, recurrence: ["", "Do", ""], minutes: nil)
            #expect(line == "\(ChallengePriority.medium.label) · Do")
            #expect(!line.contains(" ·  · "))
        }

        @Test func everyPriorityLeadsTheLine() {
            for priority in ChallengePriority.allCases {
                let line = ChallengeRowCaption.text(priority: priority, recurrence: ["Täglich"], minutes: 15)
                #expect(line.hasPrefix(priority.label + " · "))
                #expect(line.hasSuffix(Strings.General.minutes(15)))
            }
        }

        @MainActor @Test func weeklyRecurrenceSplitsIntoFrequencyAndDays() {
            let parts = RecurrenceText.parts(recurrence: .weekly, interval: 1, weekdays: [5], start: nil)
            #expect(parts.count == 2)
            #expect(parts.last == RecurrenceText.weekdayList([5]))
        }

        @MainActor @Test func recurrenceDescriptionIsItsPartsJoinedByTheSeparator() {
            let parts = RecurrenceText.parts(recurrence: .weekly, interval: 1, weekdays: [2, 4], start: nil)
            let text = RecurrenceText.describe(recurrence: .weekly, interval: 1, weekdays: [2, 4], start: nil)
            #expect(text == parts.joined(separator: ChallengeRowCaption.separator))
        }
    }
}
