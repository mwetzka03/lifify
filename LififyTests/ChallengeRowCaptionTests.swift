import Foundation
import LififyChallenges
import LififyCore
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The caption line of a challenge row: the priority leads, then repetition and minutes.
    @Suite("Challenge row caption")
    struct ChallengeRowCaptionTests {
        @Test func priorityLeadsTheRepetitionAndMinutes() {
            let line = ChallengeRowCaption.text(priority: .high, recurrence: "Wöchentlich", minutes: 30)
            #expect(line == "\(ChallengePriority.high.label) · Wöchentlich - \(Strings.General.minutes(30))")
        }

        @Test func oneTimeChallengeShowsOnlyItsPriorityWithoutMinutes() {
            let line = ChallengeRowCaption.text(priority: .medium, recurrence: nil, minutes: nil)
            #expect(line == ChallengePriority.medium.label)
        }

        @Test func oneTimeChallengeKeepsItsMinutesAfterThePriority() {
            let line = ChallengeRowCaption.text(priority: .low, recurrence: nil, minutes: 20)
            #expect(line == "\(ChallengePriority.low.label) · \(Strings.General.minutes(20))")
        }

        @Test func zeroMinutesAreLeftOut() {
            let line = ChallengeRowCaption.text(priority: .high, recurrence: "Täglich", minutes: 0)
            #expect(line == "\(ChallengePriority.high.label) · Täglich")
        }

        @Test func repetitionWithoutMinutesKeepsItsText() {
            let line = ChallengeRowCaption.text(priority: .medium, recurrence: "Montag, Mittwoch", minutes: nil)
            #expect(line == "\(ChallengePriority.medium.label) · Montag, Mittwoch")
        }

        @Test func everyPriorityLeadsTheLine() {
            for priority in ChallengePriority.allCases {
                let line = ChallengeRowCaption.text(priority: priority, recurrence: "Täglich", minutes: nil)
                #expect(line.hasPrefix(priority.label + " · "))
            }
        }
    }
}
