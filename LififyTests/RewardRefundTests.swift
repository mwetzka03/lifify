import Foundation
import LififyChallenges
import LififyCore
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Giving a bought shop reward back from the wallet.
    @Suite("Reward refund")
    @MainActor
    struct RewardRefundTests {
        private func buy(_ reward: RewardItem, minutes: Int? = nil, in store: TestStore) throws -> CoinTransaction {
            let all = try store.context.fetch(FetchDescriptor<CoinTransaction>())
            #expect(ChallengeService.purchase(reward: reward, minutes: minutes, transactions: all, context: store.context))
            return try #require(try store.context.fetch(FetchDescriptor<CoinTransaction>()).first { $0.amount < 0 })
        }

        private func balance(_ store: TestStore) throws -> Int {
            ChallengeService.walletBalance(transactions: try store.context.fetch(FetchDescriptor<CoinTransaction>()))
        }

        @Test func aRefundReturnsTheCoinsAndRemovesThePurchase() async throws {
            try await withTestStore { store in
                let reward = RewardItem(title: "Fast Food", price: 30)
                store.context.insert(reward)
                store.context.insert(CoinTransaction(title: "Start", amount: 100))
                let payment = try buy(reward, in: store)
                try #expect(balance(store) == 70)
                #expect(ChallengeService.refund(transaction: payment, context: store.context))
                try #expect(balance(store) == 100)
                try #expect(store.context.fetch(FetchDescriptor<RewardPurchase>()).isEmpty)
            }
        }

        @Test func aTimedPurchaseIsRefundedAtItsChosenPrice() async throws {
            try await withTestStore { store in
                let reward = RewardItem(title: "Gaming", price: 60)
                store.context.insert(reward)
                store.context.insert(CoinTransaction(title: "Start", amount: 100))
                TimedRewardStore.setCurve(.linear, for: reward.id)
                let payment = try buy(reward, minutes: 45, in: store)
                try #expect(balance(store) == 55)
                ChallengeService.refund(transaction: payment, context: store.context)
                try #expect(balance(store) == 100)
            }
        }

        @Test func aSingleUseRewardComesBackIntoTheShop() async throws {
            try await withTestStore { store in
                let reward = RewardItem(title: "Kino", price: 10)
                store.context.insert(reward)
                store.context.insert(CoinTransaction(title: "Start", amount: 50))
                RewardPolicyStore.setAllowsMultiplePurchases(false, for: reward.id)
                let payment = try buy(reward, in: store)
                #expect(!reward.isActive)
                ChallengeService.refund(transaction: payment, context: store.context)
                #expect(reward.isActive)
            }
        }

        @Test func aRefundRemovesTheAbstinenceExceptionItRecorded() async throws {
            try await withTestStore { store in
                let quit = ChallengeItem(title: "Bier", category: .abstinence)
                let reward = RewardItem(title: "Ausnahme", price: 10)
                store.context.insert(quit)
                store.context.insert(reward)
                store.context.insert(CoinTransaction(title: "Start", amount: 50))
                AbstinenceSettings.setRewardLink(quit.id, for: reward.id)
                let payment = try buy(reward, in: store)
                #expect(AbstinenceSettings.exceptions(for: quit.id).count == 1)
                ChallengeService.refund(transaction: payment, context: store.context)
                #expect(AbstinenceSettings.exceptions(for: quit.id).isEmpty)
            }
        }

        @Test func earnedCoinsAndFreezesCannotBeRefunded() async throws {
            try await withTestStore { store in
                let earned = CoinTransaction(title: "Check-off", amount: 5, referenceID: UUID())
                let freeze = CoinTransaction(title: "Streak freeze: X", amount: -20, referenceID: UUID())
                store.context.insert(earned)
                store.context.insert(freeze)
                #expect(!ChallengeService.refund(transaction: earned, context: store.context))
                #expect(!ChallengeService.refund(transaction: freeze, context: store.context))
                try #expect(balance(store) == -15)
            }
        }
    }
}
