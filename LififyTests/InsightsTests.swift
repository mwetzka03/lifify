import Foundation
import LififyCore
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The links between areas and the rule that each side needs enough days.
    @Suite("Insights")
    struct InsightsTests {
        /// Consecutive day keys from 1 March 2026.
        private func keys(_ count: Int) -> [String] {
            (0..<count).map { date(2026, 3, 1).addingTimeInterval(Double($0) * 86_400).dayKey }
        }

        @Test func spendingOnTrainingDaysIsComparedOnlyWithEnoughDaysOnBothSides() {
            let days = keys(14).enumerated().map { index, key in
                InsightDay(dayKey: key, trained: index.isMultiple(of: 2), spentCents: index.isMultiple(of: 2) ? 800 : 1_000)
            }
            let found = Insights.find(days)
            #expect(found.map(\.id) == ["spending"])
            #expect(found.first?.text.contains("20") == true)
            #expect(Insights.find(Array(days.prefix(13))).isEmpty)
        }

        @Test func aSmallGapOrUnknownSpendingGivesNoSentence() {
            let close = keys(20).enumerated().map { index, key in
                InsightDay(dayKey: key, trained: index.isMultiple(of: 2), spentCents: index.isMultiple(of: 2) ? 950 : 1_000)
            }
            #expect(Insights.find(close).isEmpty)
            let unknown = keys(20).enumerated().map { index, key in InsightDay(dayKey: key, trained: index.isMultiple(of: 2)) }
            #expect(Insights.find(unknown).isEmpty)
        }

        @Test func fastFoodIsCountedOnTheDayAfterAQuietDay() {
            // Quiet and active days alternate; fast food follows every quiet day.
            let days = keys(30).enumerated().map { index, key in
                InsightDay(dayKey: key, trained: false, steps: index.isMultiple(of: 2) ? 3_000 : 9_000, fastFood: !index.isMultiple(of: 2))
            }
            let found = Insights.find(days)
            #expect(found.map(\.id) == ["fastFood"])
            #expect(found.first?.days.with == 15)
        }

        @Test func energyRatingsAreComparedBetweenTrainingAndOtherDays() {
            let days = keys(16).enumerated().map { index, key in
                InsightDay(dayKey: key, trained: index.isMultiple(of: 2), energy: index.isMultiple(of: 2) ? 4 : 3)
            }
            let found = Insights.find(days)
            #expect(found.map(\.id) == ["energy"])
            #expect(found.first?.text == L("An Trainingstagen bewertest du deine Energie höher.", "On training days you rate your energy higher."))
        }
    }
}
