import Foundation
import LififyChallenges
import LififyCore
import LififyFinance
import LififyHealth
import Testing

extension LififyRuleTests {
    /// The changes from the first test on the iPhone.
    @Suite("Owner feedback 0.6.0")
    struct OwnerFeedbackTests {
        @Test func brokerNamesWithoutProviderStillFindTheirFund() {
            #expect(FundSource.resolve(isin: "IE00BGV5VN51", name: "AI & Big Data USD (Acc)") == .xtrackers(isin: "IE00BGV5VN51"))
            #expect(FundSource.resolve(isin: "IE0002PG6CA6", name: "Rare Earth & Strategic Metals USD (Acc)") == .vanEck(slug: "rare-earth-etf"))
            #expect(FundSource.resolve(isin: "IE000YU9K6K2", name: "Space Innovators USD (Acc)") == .vanEck(slug: "space-etf"))
            #expect(FundSource.resolve(isin: "IE0006WW1TQ4", name: "MSCI World Ex-USA USD (Acc)") == .xtrackers(isin: "IE0006WW1TQ4"))
            #expect(FundSource.resolve(isin: "IE000A9G9R73", name: "Space Technologies USD (Acc)") == .iShares(portfolioID: "351117"))
            #expect(FundSource.resolve(isin: "IE00BF4RFH31", name: "MSCI World Small Cap USD (Acc)") == .iShares(portfolioID: "296576"))
            #expect(FundSource.iShares(portfolioID: "351117").fileExtension == "csv")
            #expect(FundSource.resolve(isin: "FR0010755611", name: "MSCI USA Daily (2x) Leveraged EUR (Acc)") == .xtrackers(isin: "IE00BJ0KDR00"))
            #expect(FundSource.leverage(name: "MSCI USA Daily (2x) Leveraged EUR (Acc)") == 2)
        }

        @Test func thePieCombinesSlicesBelowHalfAPercent() {
            let lines = [
                LookThroughLine(id: "a", label: "A", cents: 900, fraction: 0.9, isOther: false),
                LookThroughLine(id: "b", label: "B", cents: 4, fraction: 0.004, isOther: false),
                LookThroughLine(id: "c", label: "C", cents: 2, fraction: 0.002, isOther: false),
                LookThroughLine(id: "other", label: "Sonstige", cents: 1, fraction: 0.001, isOther: true)
            ]
            let pie = DepotLookThrough.chartLines(lines, otherTitle: "Sonstige")
            #expect(pie.map(\.id) == ["a", "other"])
            #expect(pie.last?.cents == 7)
            #expect(abs((pie.last?.fraction ?? 0) - 0.007) < 0.000_001)
            #expect(DepotLookThrough.chartLines(Array(lines.prefix(1)), otherTitle: "Sonstige").count == 1)
        }

        @MainActor @Test func anISINPlanNameGivesWayToARealName() {
            #expect(SavingsPlanNames.isPlaceholder("IE0007Y8Y157", isin: "IE0007Y8Y157"))
            #expect(SavingsPlanNames.isPlaceholder(" ", isin: "IE0007Y8Y157"))
            #expect(!SavingsPlanNames.isPlaceholder("VanEck Quantum Computing", isin: "IE0007Y8Y157"))
            #expect(SavingsPlanNames.keep("VanEck Quantum Computing", over: "IE0007Y8Y157", isin: "IE0007Y8Y157") == "VanEck Quantum Computing")
            #expect(SavingsPlanNames.keep("IE0007Y8Y157", over: "Quantum", isin: "IE0007Y8Y157") == "Quantum")
        }

        @Test func theCalorieNoteFollowsTheGoal() throws {
            let under = try #require(CalorieNudge.note(goal: .loseFat, target: 2_000, eaten: 1_500))
            #expect(under.body.contains("500"))
            let over = try #require(CalorieNudge.note(goal: .loseFat, target: 2_000, eaten: 2_300))
            #expect(over.body.contains("300"))
            #expect(under.title != over.title)
            let gain = try #require(CalorieNudge.note(goal: .gainMuscle, target: 3_000, eaten: 2_200))
            #expect(gain.body.contains("800"))
            let reached = try #require(CalorieNudge.note(goal: .gainMuscle, target: 3_000, eaten: 3_100))
            #expect(reached.title != gain.title)
            let empty = try #require(CalorieNudge.note(goal: .loseFat, target: 2_000, eaten: 0))
            #expect(empty.body.contains("2000"))
            let inRange = CalorieNudge.note(goal: .maintain, target: 2_000, eaten: 1_950)?.title
            #expect(inRange != nil && inRange != CalorieNudge.note(goal: .maintain, target: 2_000, eaten: 1_000)?.title)
            #expect(CalorieNudge.note(goal: .maintain, target: nil, eaten: 100) == nil)
        }

        @Test func anOwnEveningTextReplacesTheOpenReminder() {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
            let day = calendar.date(from: DateComponents(year: 2026, month: 11, day: 8)) ?? .distantFuture
            let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 8, hour: 12)) ?? .distantFuture
            let item = ChallengeNudgeItem(id: UUID(), title: "Kalorien", clocks: [], eveningTitle: "Bisher gut gemacht", eveningBody: "500 kcal Luft")
            let requests = ChallengeNudgePlan.requests(days: [ChallengeNudgeDay(day: day, items: [item])], now: now, calendar: calendar)
            #expect(requests.count == 1)
            #expect(requests.first?.title == "Bisher gut gemacht")
            #expect(requests.first?.body == "500 kcal Luft")
        }
    }
}

extension LififyRuleTests {
    /// Each lot in a position's details shows its own gain.
    @Suite("Lot gain")
    struct LotGainTests {
        @Test func aBoughtLotGainsAgainstItsCostAndAGiftCountsFully() {
            let bought = HoldingLot(date: .now, quantity: 2, unitPriceCents: 1_000, amountCents: 2_000, isSale: false, isSavingsPlan: false)
            #expect(HoldingLotGain.cents(of: bought, priceCents: 1_100) == 200)
            #expect(HoldingLotGain.cents(of: bought, priceCents: 900) == -200)
            let cashback = HoldingLot(date: .now, quantity: 0.1, unitPriceCents: 15_000, amountCents: 1_500, isSale: false, isSavingsPlan: false, source: "cashback")
            #expect(HoldingLotGain.cents(of: cashback, priceCents: 15_100) == 1_510)
            let sale = HoldingLot(date: .now, quantity: 1, unitPriceCents: 1_000, amountCents: 1_000, isSale: true, isSavingsPlan: false)
            #expect(HoldingLotGain.cents(of: sale, priceCents: 1_100) == nil)
        }

        @Test func aForecastPurchaseGainsOnlyWhenThePriceMoves() {
            let planned = PlannedPurchase(date: .now, quantity: 0.5, unitPriceCents: 10_000, amountCents: 5_000)
            #expect(HoldingLotGain.cents(of: planned, priceCents: 10_000) == 0)
            #expect(HoldingLotGain.cents(of: planned, priceCents: 11_000) == 500)
            #expect(HoldingLotGain.cents(of: planned, priceCents: 0) == nil)
        }
    }

    /// Training plans can be copied, are sorted by name, and their tiles show as many exercise icons as fit.
    @Suite("Training plan list")
    struct TrainingPlanListTests {
        @Test func plansSortByNameNumberAware() {
            let plans = ["Push 10", "beine", "Push 2", "Arme"].map { WorkoutPlan(name: $0) }
            #expect(WorkoutPlan.alphabetical(plans).map(\.name) == ["Arme", "beine", "Push 2", "Push 10"])
        }

        @Test func aCopySharesNoIDsButKeepsTheContent() async throws {
            try await withTestStore { _ in
                let set = WorkoutPlanSet(weightKg: 40, reps: 10)
                let original = WorkoutPlan(name: "Push", exercises: [WorkoutPlanExercise(code: "bench", name: "Bankdrücken", restSeconds: 120, sets: [set])])
                let copy = original.copy(named: original.copyName)
                #expect(copy.id != original.id)
                #expect(copy.exercises.first?.id != original.exercises.first?.id)
                #expect(copy.exercises.first?.sets.first?.id != set.id)
                #expect(copy.exercises.first?.sets.first?.weightKg == 40)
                #expect(copy.exercises.first?.restSeconds == 120)
                #expect(copy.name == "Push (Kopie)")
            }
        }

        @Test func theIconStripShowsAllWhenThereIsRoomAndABadgeOtherwise() {
            #expect(OverlapStrip.split(total: 5, width: 200, side: 30, step: 22) == (5, 0))
            // 100 pt fit four icons: three are drawn, the badge takes the fourth slot.
            #expect(OverlapStrip.split(total: 6, width: 100, side: 30, step: 22) == (3, 3))
            #expect(OverlapStrip.split(total: 3, width: 10, side: 30, step: 22) == (0, 3))
        }
    }

    /// A savings plan for a fund not held yet shows in the depot forecast from its first execution.
    @Suite("Savings plan positions")
    @MainActor
    struct SavingsPlanPositionTests {
        @Test func aNewPlanGetsAnEmptyPositionThatTheForecastFills() async throws {
            try await withTestStore { store in
                FinanceClock.fix(date(2026, 3, 18, 12))
                defer { FinanceClock.fix(nil) }
                let depot = UUID()
                SavingsPlanStore.upsert(SavingsPlanRecord(
                    id: UUID(), isin: "IE00BK5BQT80", name: "All-World", amountCents: 5_000, cadenceRaw: Cadence.monthly.rawValue,
                    checkingAccountID: UUID(), portfolioAccountID: depot, holdingID: nil,
                    lastExecution: date(2026, 3, 2), historyThrough: date(2026, 3, 2), active: true
                ))
                let added = SavingsPlanPositions.ensure(context: store.context)
                let position = try #require(added.first)
                #expect(added.count == 1)
                #expect(position.quantity == 0)
                #expect(position.symbol == "IE00BK5BQT80")
                #expect(position.name == "All-World")
                #expect(SavingsPlanPositions.ensure(context: store.context).isEmpty)

                position.currentPriceCents = 10_000
                #expect(HoldingMaintenance.quantity(of: position, through: date(2026, 3, 20), holdings: [position]) == 0)
                // April, May, and June each buy 50 euros at 100 euros a share.
                #expect(abs(HoldingMaintenance.quantity(of: position, through: date(2026, 6, 20), holdings: [position]) - 1.5) < 0.000001)
            }
        }
    }

    /// The Live Activity knows the current exercise's picture.
    @Suite("Live Activity picture")
    struct LiveActivityPictureTests {
        @Test func theStateNamesTheOpenExerciseAndItsPictureFile() {
            let plan = WorkoutPlan(name: "Push", exercises: [
                WorkoutPlanExercise(code: "0025", name: "Bankdrücken", sets: [WorkoutPlanSet()]),
                WorkoutPlanExercise(code: "0047", name: "Dips", sets: [WorkoutPlanSet()])
            ])
            var session = WorkoutSession(plan: plan)
            session.exercises[0].sets[0].completed = true
            let state = WorkoutActivityProgress.state(of: session, restEndsAt: nil)
            #expect(state.exerciseCode == "0047")
            #expect(state.exercise == "Dips")
            if let url = WorkoutActivityImages.url(for: "../0047") {
                #expect(url.lastPathComponent == "0047.png")
            }
        }
    }
}

