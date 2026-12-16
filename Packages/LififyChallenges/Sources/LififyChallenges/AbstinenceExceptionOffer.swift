import Foundation
import LififyCore
import SwiftData

/// An abstinence can offer an exception in the shop: buying it lets you have one, such as a beer,
/// without breaking the run. Lifify keeps that reward itself, linked to the abstinence, and prices
/// it from the steps the run has reached: early in a run an exception is dear, at the end it costs
/// what an average step paid.
@MainActor
public enum AbstinenceExceptionOffer {
    /// The price of an exception: the average coins of all reached steps of the running run at
    /// today's difficulty, times a factor that falls linearly from 5 with one step to 1 with all
    /// steps, rounded to whole coins. It is at least the coins of the first three steps, which is
    /// also the price before any step. Example at medium: 1 to 24 hours reached (6, 9, 18, 27, 45)
    /// average 21 × 3.22 = 68 coins.
    ///
    /// - Parameter challenge: The abstinence challenge.
    /// - Returns: The price in coins, at least 1.
    public static func price(for challenge: ChallengeItem) -> Int {
        let all = AbstinenceMilestone.allCases
        let reached = AbstinenceSettings.awarded(for: challenge.id)
        let difficulty = AbstinenceSettings.difficulty(for: challenge.id)
        let coins = { (steps: [AbstinenceMilestone]) in steps.map { MilestoneBonus.abstinenceCoins($0, difficulty) } }
        let reachedCoins = coins(all.filter { reached.contains($0.rawValue) })
        let floor = coins(Array(all.prefix(3))).reduce(0, +)
        return max(1, floor, weightedAverage(of: reachedCoins, stepCount: all.count))
    }

    /// The average of the reached steps' coins times the factor 5 − 4 × (n − 1) / (count − 1), for n
    /// reached steps out of count. Computed as one fraction of whole numbers, so the price is exact
    /// and rounds half up.
    ///
    /// - Parameters:
    ///   - coins: The coins of each reached step.
    ///   - stepCount: How many steps the ladder has.
    /// - Returns: The rounded price, or 0 without a reached step.
    public static func weightedAverage(of coins: [Int], stepCount: Int) -> Int {
        let reached = coins.count
        guard reached > 0 else { return 0 }
        let span = max(stepCount - 1, 1)
        let numerator = coins.reduce(0, +) * max(5 * span - 4 * (reached - 1), span)
        let denominator = reached * span
        return (2 * numerator + denominator) / (2 * denominator)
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

    /// Makes a reward that was linked as an exception through the old picker in the reward form the
    /// kept offer of its abstinence, so that the abstinence switch manages it (title and price).
    /// An abstinence that already keeps an offer is left alone: its extra linked rewards keep
    /// working as exceptions. Several candidates give the first by title. Links to archived,
    /// deleted, or non-abstinence challenges and to inactive or missing rewards are ignored.
    /// Running it again changes nothing.
    ///
    /// - Parameter context: The database context.
    public static func adoptLegacyLinks(context: ModelContext) {
        let links = LinkTable.map(.abstinenceRewardLink)
        guard !links.isEmpty else { return }
        let rewards = ((try? context.fetch(FetchDescriptor<RewardItem>())) ?? []).filter(\.isActive)
        let challenges = ((try? context.fetch(FetchDescriptor<ChallengeItem>())) ?? [])
            .filter { $0.category == .abstinence && !$0.isArchived }
        for challenge in challenges where reward(for: challenge.id, context: context) == nil {
            let linked = rewards.filter { links[$0.id.uuidString] == challenge.id.uuidString }
            guard let first = linked.min(by: { lhs, rhs in
                let order = lhs.title.localizedStandardCompare(rhs.title)
                return order == .orderedSame ? lhs.id.uuidString < rhs.id.uuidString : order == .orderedAscending
            }) else { continue }
            LinkTable.set(.abstinenceExceptionOffer, key: challenge.id.uuidString, value: first.id.uuidString)
            refresh(challenge, context: context)
        }
        try? context.save()
    }

    /// The kept reward of an abstinence, if it still exists.
    static func reward(for challengeID: UUID, context: ModelContext) -> RewardItem? {
        guard let id = rewardID(for: challengeID) else { return nil }
        let descriptor = FetchDescriptor<RewardItem>(predicate: #Predicate { $0.id == id })
        return try? context.fetch(descriptor).first
    }

    /// "Ausnahme: Zigaretten".
    static func title(for challenge: ChallengeItem) -> String {
        "\(Strings.Challenges.exception): \(challenge.title)"
    }

    private static var details: String {
        Strings.Challenges.allowedOnceWithoutRestartingTheAbstinence
    }
}
