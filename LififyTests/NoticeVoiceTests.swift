import Foundation
import LififyCore
import LififyChallenges
import Testing
@testable import Lifify

extension LififyRuleTests {
/// The playful notification voice: rotating wordings that stay stable for one notice.
@Suite("Notification voice")
struct NoticeVoiceTests {
    @Test func aSeedAlwaysPicksTheSameWording() {
        let variants = ["a", "b", "c"]
        let first = NoticeVoice.pick(variants, seed: "2026-12-11Lesen")
        for _ in 0..<20 {
            #expect(NoticeVoice.pick(variants, seed: "2026-12-11Lesen") == first)
        }
        #expect(NoticeVoice.pick([], seed: "x").isEmpty)
    }

    @Test func wordingsRotateAcrossDays() {
        let variants = ["a", "b", "c"]
        let picks = Set((1...30).map { NoticeVoice.pick(variants, seed: String(format: "2026-12-%02d", $0)) })
        #expect(picks.count == 3)
    }

    @Test func everyOpenChallengeWordingNamesTheChallenge() {
        for day in 1...30 {
            let seed = String(format: "2026-12-%02dLesen", day)
            #expect(ChallengeNudgePlan.openBody("Lesen", seed: seed).contains("Lesen"))
            #expect(!ChallengeNudgePlan.openTitle(seed: seed).isEmpty)
        }
    }
}
}
