import Foundation
import LififyCore

/// The abstinence push. The title is the cheer. The body still names the challenge, the step, and the coins.
public enum AbstinenceCheer {
    /// The notification title of a milestone.
    public static func title(for milestone: AbstinenceMilestone) -> String {
        switch milestone {
        case .hour1: Strings.Challenges.hereWeGo
        case .hour2: Strings.Challenges.keepGoing
        case .hour4: Strings.Challenges.fourHoursAlready
        case .hour8: Strings.Challenges.eightHoursNice
        case .hour24: Strings.Challenges.aWholeDay
        case .hour72: Strings.Challenges.threeDaysStraight
        case .day7: Strings.Challenges.oneWeek
        case .day14: Strings.Challenges.twoWeeks
        case .day30: Strings.Challenges.aWholeMonth
        case .year1: Strings.Challenges.aWholeYear
        }
    }

    /// The encouraging line of a milestone.
    public static func line(for milestone: AbstinenceMilestone) -> String {
        switch milestone {
        case .hour1: Strings.Challenges.theFirstHourIsYours
        case .hour2: Strings.Challenges.twoHoursAndYouReStill
        case .hour4: Strings.Challenges.fourHoursThatFeelsGood
        case .hour8: Strings.Challenges.eightHoursReallyStrong
        case .hour24: Strings.Challenges.aWholeDayBeProudOf
        case .hour72: Strings.Challenges.threeDaysInARowKeep
        case .day7: Strings.Challenges.oneWeekThatIsAReal
        case .day14: Strings.Challenges.twoWeeksYouReInThe
        case .day30: Strings.Challenges.oneMonthThatIsBig
        case .year1: Strings.Challenges.oneYearThatIsHuge
        }
    }

    /// The notification text with the challenge and its coins.
    public static func body(challenge: String, milestone: AbstinenceMilestone, coins: Int) -> String {
        let fact = "\(challenge) · \(milestone.label). \(line(for: milestone))"
        guard coins > 0 else { return fact }
        return "\(fact) +\(coins) \(Strings.Challenges.coinsForYou)."
    }
}
