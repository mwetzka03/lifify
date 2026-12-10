import Foundation
import LififyCore
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// Where the Control Center controls lead and what the budget control shows.
    @Suite("Control Center controls")
    struct ControlRouteTests {
        private func snapshot(training: WidgetAppointment?, finance: WidgetFinance?) -> WidgetSnapshot {
            WidgetSnapshot(
                generatedAt: .now, isGerman: true, paletteRaw: "green", finance: finance, hasFinanceLock: finance == nil,
                challengesByDay: [:], nextSlot: nil, nextTraining: training, coins: 0, longestStreak: 0
            )
        }

        @Test func startTrainingOpensThePlannedSessionOrTheBoard() {
            let plan = UUID()
            let planned = snapshot(training: WidgetAppointment(title: "Push", date: .now, planID: plan), finance: nil)
            #expect(WidgetRoute.plan(in: ControlRoute.startTraining(snapshot: planned)) == plan)
            #expect(ControlRoute.startTraining(snapshot: snapshot(training: nil, finance: nil)) == ControlRoute.training)
            #expect(ControlRoute.startTraining(snapshot: nil) == ControlRoute.training)
        }

        @Test func theBudgetStaysHiddenBehindTheFinanceLock() {
            let format: (Int) -> String = { "\($0)" }
            let open = snapshot(training: nil, finance: WidgetFinance(remainingCents: 4_250, plannedCents: 10_000, dailyCents: nil, depotCents: 0, depotChangeCents: nil))
            #expect(ControlRoute.budgetText(snapshot: open, format: format) == "4250")
            #expect(ControlRoute.budgetText(snapshot: snapshot(training: nil, finance: nil), format: format) == L("Gesperrt", "Locked"))
            #expect(ControlRoute.budgetText(snapshot: nil, format: format) == "–")
        }
    }
}
