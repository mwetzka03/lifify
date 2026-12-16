import Foundation
import LififyChallenges
import LififyCore
import SwiftData
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The reward colours (gradient pairs) and the hand-over of legacy exception links.
    @Suite("Reward colors and exceptions")
    @MainActor
    struct RewardExceptionTests {
        private let formerPalette = ["#C45C6A", "#4F7CAC", "#2F9E7A", "#E09A3E", "#7B61A8", "#3D8B8B", "#D4783A", "#5B6EAE"]

        @Test func formerPaletteColorsMapToTheGradientOfTheSamePlace() {
            #expect(RewardColor.palette.count == 8)
            for (index, hex) in formerPalette.enumerated() {
                #expect(RewardColor.resolve(hex, rewardID: UUID()) == RewardColor.palette[index])
                #expect(RewardColor.resolve(hex.lowercased(), rewardID: UUID()) == RewardColor.palette[index])
            }
        }

        @Test func aStoredPairIsReadAsIs() {
            let pair = RewardColor.palette[3]
            #expect(pair.stored.split(separator: ",").count == 2)
            #expect(RewardColor.resolve(pair.stored, rewardID: UUID()) == pair)
            #expect(RewardColor.resolve("#112233, #445566", rewardID: UUID()) == RewardColor(start: "#112233", end: "#445566"))
        }

        @Test func theOldDefaultAndUnreadableValuesPickByIdAndStayStable() {
            let id = UUID()
            let pick = RewardColor.paletteGradient(for: id)
            #expect(RewardColor.palette.contains(pick))
            for stored in ["#C78335", "#c78335", "", "  ", "red", "#12345", "#GG0000", "#112233,xyz"] {
                #expect(RewardColor.resolve(stored, rewardID: id) == pick)
            }
        }

        @Test func anotherSingleColorBecomesAGradientToADarkerShade() {
            let result = RewardColor.resolve("#FF8000", rewardID: UUID())
            #expect(result.start == "#FF8000")
            #expect(result.end == "#B35A00")
        }

        @Test func aLegacyLinkBecomesTheManagedOfferWithTitleAndPrice() async throws {
            try await withTestStore { store in
                let quit = ChallengeItem(title: "Bier", category: .abstinence, startDate: date(2026, 3, 1, 12))
                let reward = RewardItem(title: "Mein Bier", price: 7)
                store.context.insert(quit)
                store.context.insert(reward)
                AbstinenceSettings.setRewardLink(quit.id, for: reward.id)

                AbstinenceExceptionOffer.adoptLegacyLinks(context: store.context)

                #expect(AbstinenceExceptionOffer.rewardID(for: quit.id) == reward.id)
                #expect(reward.title == "\(Strings.Challenges.exception): Bier")
                #expect(reward.price == AbstinenceExceptionOffer.price(for: quit))
                #expect(AbstinenceSettings.rewardLink(for: reward.id) == quit.id)
            }
        }

        @Test func anExistingOfferStaysAndTheExtraRewardStaysLinked() async throws {
            try await withTestStore { store in
                let quit = ChallengeItem(title: "Bier", category: .abstinence)
                store.context.insert(quit)
                AbstinenceExceptionOffer.set(true, for: quit, context: store.context)
                let offerID = try #require(AbstinenceExceptionOffer.rewardID(for: quit.id))
                let extra = RewardItem(title: "Extra", price: 5)
                store.context.insert(extra)
                AbstinenceSettings.setRewardLink(quit.id, for: extra.id)

                AbstinenceExceptionOffer.adoptLegacyLinks(context: store.context)

                #expect(AbstinenceExceptionOffer.rewardID(for: quit.id) == offerID)
                #expect(AbstinenceSettings.rewardLink(for: extra.id) == quit.id)
                #expect(extra.title == "Extra")
                #expect(extra.price == 5)
                #expect(try store.context.fetch(FetchDescriptor<RewardItem>()).count == 2)
            }
        }

        @Test func severalCandidatesGiveTheFirstByTitleAndRunningTwiceChangesNothing() async throws {
            try await withTestStore { store in
                let quit = ChallengeItem(title: "Bier", category: .abstinence)
                let beta = RewardItem(title: "Beta", price: 1)
                let alpha = RewardItem(title: "Alpha", price: 2)
                store.context.insert(quit)
                store.context.insert(beta)
                store.context.insert(alpha)
                AbstinenceSettings.setRewardLink(quit.id, for: beta.id)
                AbstinenceSettings.setRewardLink(quit.id, for: alpha.id)

                AbstinenceExceptionOffer.adoptLegacyLinks(context: store.context)
                AbstinenceExceptionOffer.adoptLegacyLinks(context: store.context)

                #expect(AbstinenceExceptionOffer.rewardID(for: quit.id) == alpha.id)
                #expect(beta.title == "Beta")
                #expect(AbstinenceSettings.rewardLink(for: beta.id) == quit.id)
            }
        }

        @Test func linksToArchivedOrMissingChallengesAreIgnored() async throws {
            try await withTestStore { store in
                let archived = ChallengeItem(title: "Alt", category: .abstinence)
                archived.isArchived = true
                let reward = RewardItem(title: "A", price: 3)
                let orphan = RewardItem(title: "B", price: 4)
                store.context.insert(archived)
                store.context.insert(reward)
                store.context.insert(orphan)
                AbstinenceSettings.setRewardLink(archived.id, for: reward.id)
                AbstinenceSettings.setRewardLink(UUID(), for: orphan.id)

                AbstinenceExceptionOffer.adoptLegacyLinks(context: store.context)

                #expect(AbstinenceExceptionOffer.rewardID(for: archived.id) == nil)
                #expect(reward.title == "A")
                #expect(orphan.price == 4)
            }
        }

        @Test func theOneTimeMigrationRunsOnce() async throws {
            try await withTestStore { store in
                let quit = ChallengeItem(title: "Bier", category: .abstinence)
                let reward = RewardItem(title: "Mein Bier", price: 7)
                store.context.insert(quit)
                store.context.insert(reward)
                AbstinenceSettings.setRewardLink(quit.id, for: reward.id)
                LegacyDataMigration.adoptExceptionOffers(store.context)
                #expect(AbstinenceExceptionOffer.rewardID(for: quit.id) == reward.id)
                #expect(LegacyDataMigration.isFinished(LegacyDataMigration.exceptionOfferArea, context: store.context))

                // Turned off by the owner afterwards, it must not come back on the next launch.
                AbstinenceExceptionOffer.set(false, for: quit, context: store.context)
                LegacyDataMigration.adoptExceptionOffers(store.context)
                #expect(AbstinenceExceptionOffer.rewardID(for: quit.id) == nil)
            }
        }
    }
}
