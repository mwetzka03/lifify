import Foundation
import LififyCore
import SwiftData

/// An abstinence can offer an exception in the shop: buying it lets you have one, such as a beer,
/// without breaking the run. Lifify keeps that reward itself, linked to the abstinence, and prices
/// it at the coins of the last three steps, so an exception costs what the recent progress paid.
@MainActor
public enum AbstinenceExceptionOffer {
    /// The price of an exception: the bonuses of the last three reached steps of the running run at
    /// today's difficulty, but at least the first three steps, which is also the price before any.
    ///
    /// - Parameter challenge: The abstinence challenge.
    /// - Returns: The price in coins, at least 1.
    public static func price(for challenge: ChallengeItem) -> Int {
        let all = AbstinenceMilestone.allCases
        let reached = AbstinenceSettings.awarded(for: challenge.id)
        let difficulty = AbstinenceSettings.difficulty(for: challenge.id)
        let coins = { (steps: [AbstinenceMilestone]) in steps.reduce(0) { $0 + MilestoneBonus.abstinenceCoins($1, difficulty) } }
        let lastThree = coins(Array(all.filter { reached.contains($0.rawValue) }.suffix(3)))
        return max(1, lastThree, coins(Array(all.prefix(3))))
    }

    /// The ID of the reward Lifify keeps for an abstinence, if it offers an exception.
    public static func rewardID(for challengeID: UUID) -> UUID? {
        LinkTable.map(.abstinenceExceptionOffer)[challengeID.uuidString].flatMap(UUID.init(uuidString:))
    }

    /// Turns the offer on or off: on creates the shop reward, off removes it.
    ///
    /// - Parameters:
    ///   - isOn: Whether the abstinence offers an exception.
    ///   - challenge: The abstinence challenge.
    ///   - context: The database context.
    public static func set(_ isOn: Bool, for challenge: ChallengeItem, context: ModelContext) {
        let current = reward(for: challenge.id, context: context)
        if isOn, current == nil {
            let reward = RewardItem(title: title(for: challenge), details: details, price: price(for: challenge), icon: "hourglass")
            context.insert(reward)
            AbstinenceSettings.setRewardLink(challenge.id, for: reward.id)
            LinkTable.set(.abstinenceExceptionOffer, key: challenge.id.uuidString, value: reward.id.uuidString)
        } else if !isOn {
            if let current {
                AbstinenceSettings.setRewardLink(nil, for: current.id)
                context.delete(current)
            }
            LinkTable.set(.abstinenceExceptionOffer, key: challenge.id.uuidString, value: nil)
        }
        refresh(challenge, context: context)
    }

    /// Keeps the reward's title and price in line with the abstinence; a reward deleted in the shop
    /// turns the offer off.
    public static func refresh(_ challenge: ChallengeItem, context: ModelContext) {
        guard rewardID(for: challenge.id) != nil else { return }
        guard let reward = reward(for: challenge.id, context: context) else {
            LinkTable.set(.abstinenceExceptionOffer, key: challenge.id.uuidString, value: nil)
            return
        }
        let target = price(for: challenge)
        if reward.price != target { reward.price = target }
        if reward.title != title(for: challenge) { reward.title = title(for: challenge) }
    }

    /// The kept reward of an abstinence, if it still exists.
    static func reward(for challengeID: UUID, context: ModelContext) -> RewardItem? {
        guard let id = rewardID(for: challengeID) else { return nil }
        let descriptor = FetchDescriptor<RewardItem>(predicate: #Predicate { $0.id == id })
        return try? context.fetch(descriptor).first
    }

    /// "Ausnahme: Zigaretten".
    static func title(for challenge: ChallengeItem) -> String {
        "\(L("Ausnahme", "Exception")): \(challenge.title)"
    }

    private static var details: String {
        L("Einmal erlaubt, ohne dass die Abstinenz neu startet. Kostet so viel wie die letzten drei geschafften Stufen.",
          "Allowed once without restarting the abstinence. Costs as much as the last three reached steps.")
    }
}
