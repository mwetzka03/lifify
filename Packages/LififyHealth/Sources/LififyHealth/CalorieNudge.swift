import Foundation
import LififyCore

/// The evening note of the calorie challenge: how the day stands against the body goal.
public enum CalorieNudge {
    /// A notification's title and text.
    public struct Note: Equatable, Sendable {
        public let title: String
        public let body: String
    }

    /// Words the day's calories for the goal.
    ///
    /// Losing fat keeps under the target, building muscle has to reach it, and maintaining stays
    /// inside 90 to 110 percent, the same rule that pays the challenge.
    ///
    /// - Parameters:
    ///   - goal: The body goal.
    ///   - target: The day's calorie target.
    ///   - eaten: The confirmed calories of the day.
    /// - Returns: The note, or `nil` without a target.
    public static func note(goal: BodyGoal, target: Int?, eaten: Int) -> Note? {
        guard let target, target > 0 else { return nil }
        guard eaten > 0 else { return empty(goal: goal, target: target) }
        switch goal {
        case .loseFat: return deficit(target: target, eaten: eaten)
        case .gainMuscle: return surplus(target: target, eaten: eaten)
        case .maintain: return maintain(target: target, eaten: eaten)
        }
    }

    /// No meal entered yet.
    private static func empty(goal: BodyGoal, target: Int) -> Note {
        let aim = switch goal {
        case .loseFat: Strings.Health.atMostKcal(target)
        case .gainMuscle: Strings.Health.atLeastKcal(target)
        case .maintain: Strings.Health.aboutKcal(target)
        }
        return Note(
            title: Strings.Health.hungryForData,
            body: Strings.Health.noMealEnteredYetYourGoal(aim)
        )
    }

    /// Losing fat: under the target is good.
    private static func deficit(target: Int, eaten: Int) -> Note {
        guard eaten <= target else {
            return Note(
                title: Strings.Health.aLittleOver,
                body: Strings.Health.ofKcalKcalOverTheGoal(eaten, target, eaten - target)
            )
        }
        return Note(
            title: Strings.Health.nailingItSoFar,
            body: Strings.Health.ofKcalYouStillHaveKcal(eaten, target, target - eaten)
        )
    }

    /// Building muscle: the target has to be reached.
    private static func surplus(target: Int, eaten: Int) -> Note {
        guard eaten < target else {
            return Note(
                title: Strings.Health.goalReached,
                body: Strings.Health.ofKcalStrongEnoughEnergyTo(eaten, target)
            )
        }
        return Note(
            title: Strings.Health.roomForMore,
            body: Strings.Health.ofKcalKcalStillToGo(eaten, target, target - eaten)
        )
    }

    /// Maintaining: inside 90 to 110 percent.
    private static func maintain(target: Int, eaten: Int) -> Note {
        let low = NutritionPlan.percent(target, 90)
        let high = NutritionPlan.percent(target, 110)
        if eaten < low {
            return Note(
                title: Strings.Health.aBitToGo,
                body: Strings.Health.ofKcalKcalToReachThe(eaten, target, low - eaten)
            )
        }
        if eaten > high {
            return Note(
                title: Strings.Health.aLittleOver,
                body: Strings.Health.kcalKcalAboveTheRange(eaten, eaten - high)
            )
        }
        return Note(
            title: Strings.Health.bullseye,
            body: Strings.Health.ofKcalJustRight(eaten, target)
        )
    }
}
