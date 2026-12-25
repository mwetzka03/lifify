import Foundation
import LififyChallenges
import LififyCore
import LififyHealth
import SwiftData
import Testing
@testable import Lifify

/// Answers the calls of a sync from a script and remembers which periods were asked for.
private final class ScriptedYummai: YummaiFetching, @unchecked Sendable {
    private let lock = NSLock()
    private var script: [@Sendable (String, String) throws -> YummaiResponse]
    private(set) var ranges: [(from: String, to: String)] = []

    init(_ script: [@Sendable (String, String) throws -> YummaiResponse]) { self.script = script }

    /// Answers every call with the same entries for the period asked for.
    static func always(_ entries: [YummaiEntry]) -> ScriptedYummai {
        ScriptedYummai([{ from, to in YummaiResponse(from: from, to: to, entries: entries.filter { $0.date >= from && $0.date <= to }) }])
    }

    func load(from: String, to: String) async throws -> YummaiResponse {
        try take(from, to)(from, to)
    }

    /// Notes the call and returns the next scripted answer.
    private func take(_ from: String, _ to: String) -> @Sendable (String, String) throws -> YummaiResponse {
        lock.withLock {
            ranges.append((from, to))
            return script.count > 1 ? script.removeFirst() : script[0]
        }
    }
}

/// Answers HTTP calls of the client without a network.
private final class StubURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var handler: ((URLRequest) -> (Int, [String: String], Data))?
    nonisolated(unsafe) static var lastRequest: URLRequest?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.lastRequest = request
        let (status, headers, body) = Self.handler?(request) ?? (500, [:], Data())
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: headers)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

extension LififyRuleTests {
    /// The Yummai sync replaces only Yummai meals and never leaves a gap.
    @Suite("Yummai sync")
    @MainActor
    struct YummaiSyncTests {
        private let today = date(2026, 12, 25)

        private func key(_ offset: Int) -> String { NutritionPlan.dayKey(days(offset, after: today)) }

        private func entry(_ id: String, day: Int = 0, title: String = "Porridge", calories: Double = 410) -> YummaiEntry {
            YummaiEntry(
                id: id, title: title, createdAt: "\(key(day))T08:10:00.000", date: key(day),
                nutrients: ["caloriesKcal": calories, "proteinG": 14.3, "sugarG": 9]
            )
        }

        private func manual(_ title: String, day: Int = 0) -> MealRecord {
            MealRecord(dayKey: key(day), title: title, createdAt: days(day, after: today), source: .manual, status: .confirmed)
        }

        private func yummaiMeals() -> [MealRecord] { MealLog.all().filter { $0.source == .yummai } }

        @Test func aMealDeletedInYummaiDisappears() async throws {
            try await withTestStore { _ in
                _ = await YummaiSync.run(client: ScriptedYummai.always([entry("a"), entry("b", title: "Suppe")]), today: today)
                #expect(Set(yummaiMeals().map(\.title)) == ["Porridge", "Suppe"])
                let result = await YummaiSync.run(client: ScriptedYummai.always([entry("a")]), today: today)
                #expect(yummaiMeals().map(\.yummaiID) == ["a"])
                #expect(result.changed)
            }
        }

        @Test func manualAndPhotoMealsStayThroughAReplacement() async throws {
            try await withTestStore { _ in
                MealLog.upsert(manual("Brot", day: -2))
                MealLog.upsert(MealRecord(dayKey: key(-1), title: "Foto", source: .photo, status: .confirmed, photoName: "a.jpg"))
                _ = await YummaiSync.run(client: ScriptedYummai.always([entry("a", day: -1)]), today: today)
                _ = await YummaiSync.run(client: ScriptedYummai.always([]), today: today)
                #expect(Set(MealLog.all().map(\.title)) == ["Brot", "Foto"])
            }
        }

        @Test func aSecondCallAddsNoDuplicateAndChangesNothing() async throws {
            try await withTestStore { _ in
                let client = ScriptedYummai.always([entry("a"), entry("b", title: "Suppe")])
                let first = await YummaiSync.run(client: client, today: today)
                let ids = yummaiMeals().map(\.id).sorted { $0.uuidString < $1.uuidString }
                let second = await YummaiSync.run(client: client, today: today)
                #expect(first.changed)
                #expect(!second.changed)
                #expect(yummaiMeals().map(\.id).sorted { $0.uuidString < $1.uuidString } == ids)
                #expect(MealLog.all().count == 2)
            }
        }

        @Test func anErrorChangesNothing() async throws {
            try await withTestStore { _ in
                _ = await YummaiSync.run(client: ScriptedYummai.always([entry("a")]), today: today)
                let before = MealLog.all()
                let last = YummaiState.lastSync()
                for error in [YummaiError.unauthorized, .rateLimited(retryAfter: 5), .server(status: 500), .network, .malformed] {
                    let result = await YummaiSync.run(client: ScriptedYummai([{ _, _ in throw error }]), today: today)
                    #expect(result.error == error)
                    #expect(!result.changed)
                }
                #expect(MealLog.all() == before)
                #expect(YummaiState.lastSync() == last)
            }
        }

        @Test func aTruncatedAnswerIsNeverApplied() async throws {
            try await withTestStore { _ in
                _ = await YummaiSync.run(client: ScriptedYummai.always([entry("a")]), today: today)
                let before = MealLog.all()
                let broken = ScriptedYummai([{ from, to in YummaiResponse(from: from, to: to, entries: [], truncated: true) }])
                let result = await YummaiSync.run(client: broken, today: today)
                #expect(result.error == .truncated)
                #expect(MealLog.all() == before)
            }
        }

        @Test func aTruncatedBlockIsHalvedAndLoadedAgain() async throws {
            try await withTestStore { _ in
                YummaiState.reset()
                AppDefaults.store.set(key(-9), forKey: YummaiState.startKey)
                let (start, end, meal) = (key(-9), key(0), entry("a", day: -9))
                let wide = ScriptedYummai([{ from, to in
                    YummaiResponse(
                        from: from, to: to,
                        entries: [meal].filter { $0.date >= from && $0.date <= to },
                        truncated: from == start && to == end
                    )
                }])
                let result = await YummaiSync.run(client: wide, today: today)
                #expect(result.error == nil)
                #expect(yummaiMeals().map(\.yummaiID) == ["a"])
                #expect(wide.ranges.count == 3)
            }
        }

        @Test func aLongPauseLoadsInBlocksWithoutAGap() async throws {
            try await withTestStore { _ in
                AppDefaults.store.set(key(-300), forKey: YummaiState.startKey)
                AppDefaults.store.set(key(-200), forKey: YummaiState.lastSyncKey)
                let client = ScriptedYummai.always([])
                let result = await YummaiSync.run(client: client, today: today)
                #expect(result.error == nil)
                #expect(client.ranges.first?.from == key(-206))
                #expect(client.ranges.last?.to == key(0))
                for (previous, next) in zip(client.ranges, client.ranges.dropFirst()) {
                    #expect(next.from == NutritionPlan.dayKey(days(1, after: NutritionPlan.date(from: previous.to)!)))
                }
                for range in client.ranges {
                    let span = Calendar.current.dateComponents([.day], from: NutritionPlan.date(from: range.from)!, to: NutritionPlan.date(from: range.to)!).day!
                    #expect(span + 1 <= YummaiSync.blockDays)
                }
                #expect(YummaiState.lastSync() == key(0))
            }
        }

        @Test func nothingIsLoadedBeforeTheStartDay() async throws {
            try await withTestStore { _ in
                MealLog.upsert(manual("Alt", day: -5))
                let client = ScriptedYummai.always([])
                _ = await YummaiSync.run(client: client, today: today)
                #expect(YummaiState.startDay() == key(-4))
                #expect(client.ranges.first?.from == key(-4))
                AppDefaults.store.set(key(0), forKey: YummaiState.lastSyncKey)
                let again = ScriptedYummai.always([])
                _ = await YummaiSync.run(client: again, today: today)
                #expect(again.ranges.first?.from == key(-4))
            }
        }

        @Test func theStartDayFollowsTheLastOlderMealWithinLimits() {
            let calendar = Calendar.current
            let old = manual("Alt", day: -10)
            #expect(YummaiSync.initialStart(meals: [old], today: today, calendar: calendar) == key(-9))
            #expect(YummaiSync.initialStart(meals: [manual("Heute")], today: today, calendar: calendar) == key(0))
            #expect(YummaiSync.initialStart(meals: [manual("Morgen", day: 3)], today: today, calendar: calendar) == key(0))
            #expect(YummaiSync.initialStart(meals: [], today: today, calendar: calendar) == key(-93))
            #expect(YummaiSync.initialStart(meals: [manual("Uralt", day: -200)], today: today, calendar: calendar) == key(-93))
            var fromYummai = manual("Y", day: -1)
            fromYummai.source = .yummai
            #expect(YummaiSync.initialStart(meals: [fromYummai], today: today, calendar: calendar) == key(-93))
        }

        @Test func aSyncAfterTheStartSkipsNothingWhenOpenedTwice() async throws {
            try await withTestStore { _ in
                let client = ScriptedYummai.always([])
                _ = await YummaiSync.run(client: client, today: today)
                let second = ScriptedYummai.always([])
                _ = await YummaiSync.run(client: second, today: days(3, after: today))
                #expect(second.ranges.first?.from == key(-6))
                #expect(second.ranges.last?.to == key(3))
            }
        }

        @Test func aYummaiMealIsReadOnlyAndCountsInTheDay() async throws {
            try await withTestStore { _ in
                _ = await YummaiSync.run(client: ScriptedYummai.always([entry("a", calories: 410), entry("b", calories: 200)]), today: today)
                let meals = NutritionPlan.onDay(key(0), meals: MealLog.all())
                #expect(meals.allSatisfy { $0.isReadOnly })
                #expect(meals.allSatisfy { $0.status == .confirmed })
                #expect(NutritionPlan.rounded(.calories, meals: meals) == 610)
            }
        }

        @Test func nutrientsAreMappedAndTheTimeIsLocal() {
            let record = YummaiMapping.meal(from: entry("a"))
            #expect(record.amount(.calories) == 410)
            #expect(record.amount(.protein) == 14.3)
            #expect(record.nutrients.count == 2)
            let parts = Calendar.current.dateComponents([.hour, .minute], from: record.createdAt)
            #expect(parts.hour == 8 && parts.minute == 10)
            #expect(record.yummaiID == "a" && record.source == .yummai)
        }

        @Test func theCalorieChallengeFollowsTheMeals() async throws {
            try await withTestStore { store in
                let result = await YummaiSyncService.syncIfConfigured(context: store.context, sessions: [], client: ScriptedYummai.always([entry("a")]))
                #expect(result == nil)
                YummaiKey.save("ymk_test")
                defer { YummaiKey.clear() }
                let synced = await YummaiSyncService.syncIfConfigured(context: store.context, sessions: [], client: ScriptedYummai.always([entry("a")]))
                #expect(synced?.changed == true)
                let challenges = try store.all(ChallengeItem.self)
                #expect(challenges.contains { $0.externalIdentifier == NutritionLedger.challengeMark })
            }
        }
    }

    /// The HTTP client follows the Yummai guide.
    @Suite("Yummai client")
    @MainActor
    struct YummaiClientTests {
        private func client(key: String? = "ymk_test_key") -> YummaiClient {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.protocolClasses = [StubURLProtocol.self]
            return YummaiClient(session: URLSession(configuration: configuration), readKey: { key })
        }

        private let body = Data("""
        {"from":"2026-12-15","to":"2026-12-16","generatedAt":"x","goals":null,"days":[],
         "entries":[{"id":"9f2c","title":"Porridge","kind":"scan","source":"Foto","createdAt":"2026-12-15T08:10:00.000",
         "date":"2026-12-15","weightG":null,"nutrients":{"caloriesKcal":410},"items":[],"updatedAt":"x"}],"truncated":false}
        """.utf8)

        @Test func theKeyGoesOnlyIntoTheAuthorizationHeader() async throws {
            StubURLProtocol.handler = { [body] _ in (200, [:], body) }
            let response = try await client().load(from: "2026-12-15", to: "2026-12-16")
            let request = try #require(StubURLProtocol.lastRequest)
            #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer ymk_test_key")
            #expect(request.url?.absoluteString.contains("ymk_") == false)
            #expect(request.url?.query == "from=2026-12-15&to=2026-12-16")
            #expect(request.httpMethod == "GET")
            #expect(response.entries.map(\.id) == ["9f2c"])
            #expect(response.truncated == false)
        }

        @Test func everyStatusOtherThan200IsAnError() async throws {
            let cases: [(Int, YummaiError)] = [
                (400, .invalidRange), (401, .unauthorized), (429, .rateLimited(retryAfter: 12)), (500, .server(status: 500)), (405, .server(status: 405))
            ]
            for (status, expected) in cases {
                StubURLProtocol.handler = { [body] _ in (status, ["Retry-After": "12"], body) }
                do {
                    _ = try await client().load(from: "2026-12-15", to: "2026-12-16")
                    Issue.record("Status \(status) must fail")
                } catch {
                    #expect(error as? YummaiError == expected)
                }
            }
        }

        @Test func aMissingKeyOrBrokenJSONFails() async throws {
            StubURLProtocol.handler = { _ in (200, [:], Data("{}".utf8)) }
            await #expect(throws: YummaiError.malformed) { try await client().load(from: "2026-12-15", to: "2026-12-16") }
            await #expect(throws: YummaiError.notConfigured) { try await client(key: nil).load(from: "2026-12-15", to: "2026-12-16") }
        }
    }

    /// The new optional column keeps old data.
    @Suite("Yummai storage")
    @MainActor
    struct YummaiStorageTests {
        @Test func storeFromVersion071KeepsItsMealsAndTakesTheNewColumn() async throws {
            try await withTestStore { _ in
                try FileManager.default.createDirectory(at: AppFiles.supportDirectory, withIntermediateDirectories: true)
                let url = AppFiles.supportDirectory.appendingPathComponent("default.store")
                let schema = Schema(versionedSchema: LififySchemaV10.self)
                let id = UUID()
                do {
                    let old = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
                    old.mainContext.insert(LififySchemaV3.StoredMeal(mealID: id, dayKey: "2026-12-20", title: "Brot", sourceRaw: "photo"))
                    try old.mainContext.save()
                }
                let container = try StoreRecoveryService.makeContainer(url: url)
                let meal = try #require(try container.mainContext.fetch(FetchDescriptor<StoredMeal>()).first)
                #expect(meal.mealID == id && meal.title == "Brot" && meal.sourceRaw == "photo")
                #expect(meal.yummaiID == nil)
                meal.yummaiID = "y1"
                try container.mainContext.save()
                let reopened = try StoreRecoveryService.makeContainer(url: url)
                #expect(try reopened.mainContext.fetch(FetchDescriptor<StoredMeal>()).first?.yummaiID == "y1")
            }
        }

        @Test func theYummaiIDSurvivesTheBackupJSONAndOldJSONStillReads() async throws {
            try await withTestStore { _ in
                MealLog.upsert(MealRecord(dayKey: "2026-12-20", title: "Y", source: .yummai, status: .confirmed, yummaiID: "abc"))
                let json = MealLog.exportJSON()
                MealLog.restore(json: json)
                #expect(MealLog.all().first?.yummaiID == "abc")
                let old = #"[{"id":"\#(UUID().uuidString)","dayKey":"2026-12-01","title":"Alt","source":"photo","status":"confirmed"}]"#
                MealLog.restore(json: old)
                #expect(MealLog.all().first?.yummaiID == nil)
                #expect(MealLog.all().first?.title == "Alt")
            }
        }
    }
}
