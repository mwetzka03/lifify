import Foundation
import LififyCore
import SwiftData

/// Gives a bought shop reward back: the coins return and the purchase leaves no trace.
extension ChallengeService {
    /// Whether a coin booking is the payment of a shop reward and can therefore be given back.
    /// Earned coins and streak freezes are not refundable.
    ///
    /// - Parameters:
    ///   - transaction: The booking to check.
    ///   - purchases: All reward purchases.
    public static func isRefundable(_ transaction: CoinTransaction, purchases: [RewardPurchase]) -> Bool {
        guard transaction.amount < 0, let reference = transaction.referenceID else { return false }
        return purchases.contains { $0.id == reference }
    }

    /// Refunds a reward purchase: deletes its booking and its purchase record, puts a single-use
    /// reward back into the shop, and removes the abstinence exception the purchase recorded.
    ///
    /// - Parameters:
    ///   - transaction: The payment booking of the purchase.
    ///   - context: The context holding the purchase, the booking, and the reward.
    /// - Returns: Whether a purchase was refunded; false for any other booking.
    @discardableResult
    public static func refund(transaction: CoinTransaction, context: ModelContext) -> Bool {
        let purchases = (try? context.fetch(FetchDescriptor<RewardPurchase>())) ?? []
        guard isRefundable(transaction, purchases: purchases),
              let purchase = purchases.first(where: { $0.id == transaction.referenceID })
        else { return false }
        undoSideEffects(of: purchase, context: context)
        context.delete(purchase)
        context.delete(transaction)
        try? context.save()
        return true
    }

    /// Reverts what `purchase(reward:)` did besides the booking: the single-use switch and the exception.
    private static func undoSideEffects(of purchase: RewardPurchase, context: ModelContext) {
        let rewardID = purchase.rewardID
        if !RewardPolicyStore.allowsMultiplePurchases(for: rewardID) {
            let rewards = (try? context.fetch(FetchDescriptor<RewardItem>())) ?? []
            rewards.first { $0.id == rewardID }?.isActive = true
        }
        guard let challengeID = AbstinenceSettings.rewardLink(for: rewardID) else { return }
        // The exception has no link to the purchase; the one closest in time belongs to it.
        let match = AbstinenceSettings.exceptions(for: challengeID)
            .filter { $0.rewardID == rewardID }
            .min { abs($0.date.timeIntervalSince(purchase.date)) < abs($1.date.timeIntervalSince(purchase.date)) }
        if let match { AbstinenceSettings.removeException(match.id, for: challengeID) }
    }
}
