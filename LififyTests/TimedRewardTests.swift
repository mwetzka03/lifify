import Foundation
import LififyChallenges
import LififyCore
import LififyHealth
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Shop rewards bought by time with a slider.
    @Suite("Timed rewards")
    @MainActor
    struct TimedRewardTests {
        @Test func theSliderRunsFromFiveMinutesToEightHoursInQuarterHours() {
            let steps = TimedRewardPricing.steps
            #expect(steps.first == 5)
            #expect(steps.last == 480)
            #expect(steps.count == 33)
            #expect(Array(steps.dropFirst()).allSatisfy { $0 % 15 == 0 })
        }

        @Test func aLinearPriceCountsEveryMinuteTheSame() {
            #expect(TimedRewardPricing.price(minutes: 5, pricePerHour: 60, curve: .linear) == 5)
            #expect(TimedRewardPricing.price(minutes: 90, pricePerHour: 60, curve: .linear) == 90)
            #expect(TimedRewardPricing.price(minutes: 480, pricePerHour: 60, curve: .linear) == 480)
        }

        @Test func partCoinsRoundUpAndATimeCostsAtLeastOneCoin() {
            #expect(TimedRewardPricing.price(minutes: 5, pricePerHour: 10, curve: .linear) == 1)
            #expect(TimedRewardPricing.price(minutes: 15, pricePerHour: 10, curve: .linear) == 3)
            #expect(TimedRewardPricing.price(minutes: 5, pricePerHour: 0, curve: .linear) == 0)
        }

        @Test func discountAndSurchargeChangeOnlyTheTimeAfterTwoAndFourHours() {
            #expect(TimedRewardPricing.price(minutes: 120, pricePerHour: 60, curve: .discount) == 120)
            #expect(TimedRewardPricing.price(minutes: 180, pricePerHour: 60, curve: .discount) == 174)
            #expect(TimedRewardPricing.price(minutes: 180, pricePerHour: 60, curve: .surcharge) == 195)
            #expect(TimedRewardPricing.price(minutes: 480, pricePerHour: 60, curve: .discount) == 420)
            #expect(TimedRewardPricing.price(minutes: 480, pricePerHour: 60, curve: .surcharge) == 630)
        }

        @Test func aLongerTimeNeverCostsLess() {
            for curve in TimedRewardCurve.allCases {
                let prices = TimedRewardPricing.steps.map { TimedRewardPricing.price(minutes: $0, pricePerHour: 45, curve: curve) }
                #expect(zip(prices, prices.dropFirst()).allSatisfy { $0 <= $1 }, "\(curve)")
            }
        }

        @Test func aTimedPurchaseBooksThePriceOfTheChosenTime() async throws {
            try await withTestStore { store in
                let reward = RewardItem(title: "Gaming", price: 60)
                store.context.insert(reward)
                store.context.insert(CoinTransaction(title: "Start", amount: 100))
                TimedRewardStore.setCurve(.linear, for: reward.id)
                let bought = ChallengeService.purchase(
                    reward: reward, minutes: 45,
                    transactions: try store.context.fetch(FetchDescriptor<CoinTransaction>()), context: store.context
                )
                #expect(bought)
                let purchase = try #require(try store.context.fetch(FetchDescriptor<RewardPurchase>()).first)
                #expect(purchase.price == 45)
                #expect(purchase.title != reward.title)
                let wallet = ChallengeService.walletBalance(transactions: try store.context.fetch(FetchDescriptor<CoinTransaction>()))
                #expect(wallet == 55)
            }
        }

        @Test func aTimedPurchaseNeedsCoinsForTheChosenTimeOnly() async throws {
            try await withTestStore { store in
                let reward = RewardItem(title: "Gaming", price: 60)
                store.context.insert(reward)
                store.context.insert(CoinTransaction(title: "Start", amount: 30))
                TimedRewardStore.setCurve(.linear, for: reward.id)
                let transactions = try store.context.fetch(FetchDescriptor<CoinTransaction>())
                #expect(!ChallengeService.purchase(reward: reward, minutes: 60, transactions: transactions, context: store.context))
                #expect(ChallengeService.purchase(reward: reward, minutes: 30, transactions: transactions, context: store.context))
            }
        }

        @Test func aFixedPriceIgnoresMinutes() async throws {
            try await withTestStore { store in
                let reward = RewardItem(title: "Kino", price: 20)
                #expect(ChallengeService.rewardPrice(reward, minutes: 300) == 20)
                #expect(TimedRewardStore.curve(for: reward.id) == nil)
            }
        }

        @Test func theCurveSurvivesAChallengeBackupAndLeavesWithItsReward() async throws {
            try await withTestStore { store in
                let reward = RewardItem(title: "Gaming", price: 60)
                store.context.insert(reward)
                try store.context.save()
                TimedRewardStore.setCurve(.surcharge, for: reward.id)
                let data = try BackupService.exportAll(context: store.context, scope: .challenges, workoutSnapshot: nil)
                TimedRewardStore.setCurve(nil, for: reward.id)
                try BackupService.restore(data: data, into: store.context)
                let restored = try #require(try store.context.fetch(FetchDescriptor<RewardItem>()).first)
                #expect(TimedRewardStore.curve(for: restored.id) == .surcharge)
                store.context.delete(restored)
                try store.context.save()
                LinkCleanup.run(context: store.context)
                #expect(LinkTable.map(.rewardTiming).isEmpty)
            }
        }

        @Test func aRestChimeThatWouldRingLateIsSkipped() {
            let end = date(2026, 12, 15, 18)
            #expect(!RestAudioTiming.isTooLate(end: end, now: end.addingTimeInterval(-5)))
            #expect(!RestAudioTiming.isTooLate(end: end, now: end.addingTimeInterval(1)))
            #expect(RestAudioTiming.isTooLate(end: end, now: end.addingTimeInterval(30)))
        }

        @Test func theRestSoundIsPlannedFromTheEnd() {
            let now = date(2026, 12, 15, 18)
            let plan = RestAudioTiming.plan(endsAt: now.addingTimeInterval(90), now: now)
            #expect(plan == .init(duckAfter: 89.5, toneAfter: 90))
            #expect(RestAudioTiming.plan(endsAt: now.addingTimeInterval(0.2), now: now)?.duckAfter == 0)
            #expect(RestAudioTiming.plan(endsAt: now, now: now) == nil)
            #expect(RestAudioTiming.plan(endsAt: now.addingTimeInterval(-4), now: now) == nil)
        }

        @Test func theSilentLoopIsAValidWAVFile() {
            let data = RestAudioTiming.silentWAV(seconds: 1, sampleRate: 8_000)
            #expect(data.count == 44 + 16_000)
            #expect(String(decoding: data.prefix(4), as: UTF8.self) == "RIFF")
            #expect(String(decoding: data[8..<12], as: UTF8.self) == "WAVE")
            #expect(String(decoding: data[36..<40], as: UTF8.self) == "data")
            #expect(data.dropFirst(44).allSatisfy { $0 == 0 })
            let riffSize = data[4..<8].enumerated().reduce(0) { $0 + Int($1.element) << (8 * $1.offset) }
            #expect(riffSize == data.count - 8)
        }
    }
}
