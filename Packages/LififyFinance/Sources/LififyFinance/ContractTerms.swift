import Foundation
import LififyCore
import SwiftData

/// The contract terms of a fixed cost: when the term ends, how long the notice is, how the
/// contract renews, and how many days before the last day to cancel Lifify reminds.
public struct ContractTerms: Codable, Equatable, Sendable {
    /// The unit of a notice period.
    public enum NoticeUnit: String, Codable, CaseIterable, Identifiable, Sendable {
        case days, weeks, months

        public var id: String { rawValue }
        public var label: String {
            switch self {
            case .days: L("Tage", "Days")
            case .weeks: L("Wochen", "Weeks")
            case .months: L("Monate", "Months")
            }
        }
    }

    /// The end of the minimum term or of the running term.
    public var termEnd: Date
    /// The length of the notice period, in `noticeUnit`.
    public var noticeValue: Int
    public var noticeUnit: NoticeUnit
    /// How many months the contract renews by when it is not cancelled; 0 means it simply ends.
    public var renewalMonths: Int
    /// How many days before the last day to cancel the reminder comes.
    public var reminderDays: Int

    public static let standardNoticeValue = 1
    public static let standardRenewalMonths = 12
    public static let standardReminderDays = 14

    public init(
        termEnd: Date,
        noticeValue: Int = standardNoticeValue,
        noticeUnit: NoticeUnit = .months,
        renewalMonths: Int = standardRenewalMonths,
        reminderDays: Int = standardReminderDays
    ) {
        self.termEnd = termEnd
        self.noticeValue = noticeValue
        self.noticeUnit = noticeUnit
        self.renewalMonths = renewalMonths
        self.reminderDays = reminderDays
    }
}

/// The next term end that can still be cancelled, with its last day to cancel.
public struct ContractDeadline: Equatable, Sendable {
    /// The day the running term ends; without a cancellation the contract renews then.
    public let termEnd: Date
    /// The last day a cancellation reaches the provider in time.
    public let lastCancelDay: Date
    /// The day of the reminder.
    public let reminderDay: Date
}

/// The rules of contract terms.
public enum ContractRules {
    /// The next term whose last day to cancel is today or later.
    ///
    /// A term end in the past moves forward by the renewal months until its last day to cancel
    /// is not over. A contract without renewal whose last day has passed has no deadline.
    ///
    /// - Parameters:
    ///   - terms: The contract terms.
    ///   - now: Today.
    ///   - calendar: The calendar for the dates.
    /// - Returns: The deadline, or `nil` when nothing can be cancelled any more.
    public static func deadline(_ terms: ContractTerms, now: Date, calendar: Calendar = .current) -> ContractDeadline? {
        let today = calendar.startOfDay(for: now)
        let first = calendar.startOfDay(for: terms.termEnd)
        // Each renewal counts from the first term end, so a term ending on the 31st keeps the
        // month's last day instead of drifting to the 28th. 600 renewals are beyond any contract.
        for renewal in 0..<600 {
            guard renewal == 0 || terms.renewalMonths > 0,
                  let end = calendar.date(byAdding: .month, value: renewal * terms.renewalMonths, to: first) else { return nil }
            let last = lastCancelDay(before: end, terms: terms, calendar: calendar)
            if last >= today {
                let reminder = calendar.date(byAdding: .day, value: -max(terms.reminderDays, 0), to: last) ?? last
                return ContractDeadline(termEnd: end, lastCancelDay: last, reminderDay: reminder)
            }
        }
        return nil
    }

    /// The term end minus the notice period.
    public static func lastCancelDay(before end: Date, terms: ContractTerms, calendar: Calendar = .current) -> Date {
        let value = -max(terms.noticeValue, 0)
        let date: Date? = switch terms.noticeUnit {
        case .days: calendar.date(byAdding: .day, value: value, to: end)
        case .weeks: calendar.date(byAdding: .day, value: value * 7, to: end)
        case .months: calendar.date(byAdding: .month, value: value, to: end)
        }
        return date ?? end
    }
}

/// The contract terms of one fixed cost, keyed by its ID.
@Model
public final class StoredContractTerms: KeyedRecord {
    @Attribute(.unique) public var costID: String
    public var termEnd: Date
    public var noticeValue: Int
    public var noticeUnitRaw: String
    public var renewalMonths: Int
    public var reminderDays: Int

    public var recordKey: String { costID }

    /// Stores the terms of a fixed cost.
    public init(key: String, value: ContractTerms) {
        costID = key
        termEnd = value.termEnd
        noticeValue = value.noticeValue
        noticeUnitRaw = value.noticeUnit.rawValue
        renewalMonths = value.renewalMonths
        reminderDays = value.reminderDays
    }

    /// Writes changed terms into the row.
    public func update(to value: ContractTerms) {
        termEnd = value.termEnd
        noticeValue = value.noticeValue
        noticeUnitRaw = value.noticeUnit.rawValue
        renewalMonths = value.renewalMonths
        reminderDays = value.reminderDays
    }

    /// The stored terms.
    public var value: ContractTerms {
        ContractTerms(
            termEnd: termEnd,
            noticeValue: noticeValue,
            noticeUnit: ContractTerms.NoticeUnit(rawValue: noticeUnitRaw) ?? .months,
            renewalMonths: renewalMonths,
            reminderDays: reminderDays
        )
    }
}

/// Reads, writes, backs up, and reminds of the contract terms of fixed costs.
@MainActor
public enum ContractTermsStore {
    public static let backupType = "contractTerms"
    /// The identifier prefix of the cancellation reminders.
    public static let reminderPrefix = "contract-"

    /// The terms of a fixed cost, if it has any.
    public static func terms(for costID: UUID) -> ContractTerms? {
        RecordTable.map(StoredContractTerms.self)[costID.uuidString]
    }

    /// All terms by fixed-cost ID.
    public static func all() -> [UUID: ContractTerms] {
        Dictionary(uniqueKeysWithValues: RecordTable.map(StoredContractTerms.self).compactMap { key, value in
            UUID(uuidString: key).map { ($0, value) }
        })
    }

    /// Sets or removes the terms of a fixed cost.
    public static func set(_ terms: ContractTerms?, for costID: UUID) {
        RecordTable.set(StoredContractTerms.self, key: costID.uuidString, value: terms)
    }

    /// Keeps only the terms of fixed costs that still exist.
    ///
    /// - Parameter present: The IDs of the existing fixed costs.
    /// - Returns: How many terms were removed.
    @discardableResult
    public static func keep(_ present: Set<String>) -> Int {
        let values = RecordTable.map(StoredContractTerms.self)
        let kept = values.filter { present.contains($0.key) }
        guard kept.count != values.count else { return 0 }
        RecordTable.replace(StoredContractTerms.self, with: kept)
        return values.count - kept.count
    }

    /// Deletes all terms.
    public static func reset() {
        RecordTable.replace(StoredContractTerms.self, with: [:])
    }

    /// Exports the terms for a backup, one record per fixed cost.
    public static func exportRecords() -> [BackupRecord] {
        all().compactMap { id, terms in
            guard let data = try? JSONEncoder().encode(terms) else { return nil }
            return BackupRecord(type: backupType, id: id, strings: [String(decoding: data, as: UTF8.self)])
        }
        .sorted { $0.id.uuidString < $1.id.uuidString }
    }

    /// Restores the terms of one fixed cost from a backup.
    public static func restore(_ record: BackupRecord) {
        guard let text = record.strings.first,
              let terms = try? JSONDecoder().decode(ContractTerms.self, from: Data(text.utf8)) else { return }
        set(terms, for: record.id)
    }

    /// The reminders of all running fixed costs with terms, at nine in the morning.
    ///
    /// - Parameters:
    ///   - costs: All fixed costs.
    ///   - now: Today.
    /// - Returns: One reminder per fixed cost whose reminder day has not passed.
    public static func reminders(costs: [FixedCost], now: Date = FinanceClock.now) -> [(id: String, title: String, body: String, date: Date)] {
        let terms = all()
        return costs.filter(\.isActive).compactMap { cost in
            guard let contract = terms[cost.id], let deadline = ContractRules.deadline(contract, now: now) else { return nil }
            let date = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: deadline.reminderDay) ?? deadline.reminderDay
            guard date > now else { return nil }
            return (
                id: "\(reminderPrefix)\(cost.id.uuidString)",
                title: L("Kündigungsfrist naht: \(cost.name) ✂️", "Notice period ahead: \(cost.name) ✂️"),
                body: L("Noch gewollt? Kündigen bis \(AppDate.numeric(deadline.lastCancelDay)), sonst verlängert sich der Vertrag am \(AppDate.numeric(deadline.termEnd)).",
                        "Still wanted? Cancel by \(AppDate.numeric(deadline.lastCancelDay)), or the contract renews on \(AppDate.numeric(deadline.termEnd))."),
                date: date
            )
        }
    }

    /// Replaces the scheduled cancellation reminders.
    public static func scheduleReminders(costs: [FixedCost]) async {
        await LififyNotifications.replace(prefix: reminderPrefix, items: reminders(costs: costs), followsDeviceTimeZone: false)
    }
}
