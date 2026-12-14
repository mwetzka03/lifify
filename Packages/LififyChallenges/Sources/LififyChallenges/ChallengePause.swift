import Foundation
import LififyCore
import SwiftData

/// A holiday or sick time in which streaks pause.
public struct ChallengePause: Codable, Equatable, Identifiable, Sendable {
    /// Why the streaks pause; it only changes the label.
    public enum Reason: String, Codable, CaseIterable, Identifiable, Sendable {
        case holiday, sick

        public var id: String { rawValue }

        /// The reason's label.
        public var label: String {
            switch self {
            case .holiday: Strings.Challenges.holiday
            case .sick: Strings.Challenges.sick
            }
        }
    }

    public var id: UUID
    /// The first paused day.
    public var start: Date
    /// The last paused day, included.
    public var end: Date
    public var reason: Reason

    /// Creates a pause; start and end are kept in order.
    public init(id: UUID = UUID(), start: Date, end: Date, reason: Reason) {
        self.id = id
        self.start = min(start, end)
        self.end = max(start, end)
        self.reason = reason
    }

    /// Whether the pause includes a day.
    public func contains(_ day: Date, calendar: Calendar = .current) -> Bool {
        let key = calendar.startOfDay(for: day)
        return key >= calendar.startOfDay(for: start) && key <= calendar.startOfDay(for: end)
    }

    /// Whether the pause shares at least one day with a period ending before `periodEnd`.
    public func overlaps(from periodStart: Date, to periodEnd: Date, calendar: Calendar = .current) -> Bool {
        let first = calendar.startOfDay(for: start)
        let afterLast = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: end)) ?? end
        return first < periodEnd && afterLast > periodStart
    }
}

/// One stored pause, keyed by its ID.
@Model
public final class StoredChallengePause: KeyedRecord {
    @Attribute(.unique) public var pauseID: String
    public var start: Date
    public var end: Date
    public var reasonRaw: String

    public var recordKey: String { pauseID }

    /// Stores a pause.
    public init(key: String, value: ChallengePause) {
        pauseID = key
        start = value.start
        end = value.end
        reasonRaw = value.reason.rawValue
    }

    /// Writes a changed pause into the row.
    public func update(to value: ChallengePause) {
        start = value.start
        end = value.end
        reasonRaw = value.reason.rawValue
    }

    /// The pause the row stands for.
    public var value: ChallengePause {
        ChallengePause(
            id: UUID(uuidString: pauseID) ?? UUID(), start: start, end: end,
            reason: ChallengePause.Reason(rawValue: reasonRaw) ?? .holiday
        )
    }
}

/// The pauses of the streaks, and which challenges they apply to.
///
/// During a pause no streak breaks and no freeze is used: paused days need no check-off. Abstinence
/// and the step challenge keep running, because not doing something and walking do not stop on
/// holiday or when sick; the calorie challenge pauses like the others.
@MainActor
public enum ChallengePauseStore {
    /// The record type in a challenge backup.
    public static let backupType = "challengePause"

    /// All pauses, earliest first.
    public static func all() -> [ChallengePause] {
        RecordTable.map(StoredChallengePause.self).values.sorted { $0.start < $1.start }
    }

    /// Stores a new or changed pause.
    public static func save(_ pause: ChallengePause) {
        RecordTable.set(StoredChallengePause.self, key: pause.id.uuidString, value: pause)
    }

    /// Removes a pause.
    public static func remove(id: UUID) {
        RecordTable.set(StoredChallengePause.self, key: id.uuidString, value: nil)
    }

    /// Deletes all pauses.
    public static func reset() {
        RecordTable.replace(StoredChallengePause.self, with: [:])
    }

    /// The pause that includes a day, if any.
    public static func pause(on day: Date) -> ChallengePause? {
        all().first { $0.contains(day) }
    }

    /// Whether pauses apply to a challenge: all but abstinence and the step challenge.
    public static func applies(to challenge: ChallengeItem) -> Bool {
        challenge.category != .abstinence && !ChallengeCheckoff.followsSteps(challenge.externalIdentifier)
    }

    /// Exports the pauses for a backup, one record per pause.
    public static func exportRecords() -> [BackupRecord] {
        all().map { pause in
            BackupRecord(type: backupType, id: pause.id, strings: [pause.reason.rawValue], dates: [pause.start, pause.end])
        }
    }

    /// Restores one pause from a backup.
    public static func restore(_ record: BackupRecord) {
        let dates = record.dates.compactMap { $0 }
        guard dates.count == 2 else { return }
        let reason = record.strings.first.flatMap(ChallengePause.Reason.init(rawValue:)) ?? .holiday
        save(ChallengePause(id: record.id, start: dates[0], end: dates[1], reason: reason))
    }
}
