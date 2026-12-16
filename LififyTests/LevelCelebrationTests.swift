import Foundation
import LififyChallenges
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The level celebration: it shows only for a level reached after the first check.
    @Suite("Level celebration")
    @MainActor
    struct LevelCelebrationTests {
        @Test func theFirstCheckNeverCelebrates() {
            #expect(LevelCelebration.levelToCelebrate(paidLevels: [3, 4], isFirstCheck: true) == nil)
        }

        @Test func noNewLevelShowsNothing() {
            #expect(LevelCelebration.levelToCelebrate(paidLevels: [], isFirstCheck: false) == nil)
        }

        @Test func severalLevelsAtOnceShowTheHighest() {
            #expect(LevelCelebration.levelToCelebrate(paidLevels: [5, 7, 6], isFirstCheck: false) == 7)
        }

        @Test func announceAndDismissSetAndClearTheLevel() {
            let celebration = LevelCelebration()
            #expect(celebration.level == nil)
            celebration.announce(9)
            #expect(celebration.level == 9)
            celebration.dismiss()
            #expect(celebration.level == nil)
        }
    }
}
