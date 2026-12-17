import Foundation
import LififyCore

/// What Lifify remembers per account about bank notices and imports, so Home can ask for an import.
///
/// A notice booking is only a preview: the statement import or the Trade Republic sync brings the
/// real rows. The state is stored per account in ``LinkKind/importReminder`` and goes into the
/// finance backup with the other links.
public struct ImportReminderState: Codable, Equatable {
    /// The raw value of the ``BankNoticeBank`` that sent the notices.
    public var bank: String
    /// When the newest notice of the account was booked.
    public var lastNotice: Date
    /// How many notices were booked since the last import.
    public var noticeCount: Int
    /// When the person last closed the reminder with its x.
    public var dismissedAt: Date?
    /// When the last statement import or Trade Republic sync of the account finished.
    public var lastImport: Date?

    /// Creates the state of an account.
    public init(bank: String, lastNotice: Date, noticeCount: Int, dismissedAt: Date? = nil, lastImport: Date? = nil) {
        self.bank = bank
        self.lastNotice = lastNotice
        self.noticeCount = noticeCount
        self.dismissedAt = dismissedAt
        self.lastImport = lastImport
    }

    /// Whether the reminder shows: a notice came after the last close and after the last import.
    public var isDue: Bool {
        lastNotice > (dismissedAt ?? .distantPast) && lastNotice > (lastImport ?? .distantPast)
    }
}

/// One reminder on Home: an account whose notices wait for an import.
public struct ImportReminder: Equatable, Identifiable {
    /// The account the notices were booked on.
    public let accountID: UUID
    /// The bank, which decides the way in: sign-in for Trade Republic, statement import for Sparkasse.
    public let bank: BankNoticeBank
    /// How many notices came since the last import.
    public let noticeCount: Int

    /// One reminder per account, so the account is its identity.
    public var id: UUID { accountID }

    /// Creates a reminder for an account.
    public init(accountID: UUID, bank: BankNoticeBank, noticeCount: Int) {
        self.accountID = accountID
        self.bank = bank
        self.noticeCount = noticeCount
    }
}

/// Records notices and imports per account and decides which import reminders Home shows.
@MainActor
public enum ImportReminders {
    /// The setting "Ask to import after notices"; on when never set.
    public nonisolated static let enabledKey = "lifify.importReminder.enabled"

    /// Whether Home asks to import after notices.
    public static var isEnabled: Bool { AppDefaults.store.object(forKey: enabledKey) as? Bool ?? true }

    /// Notes a booked notice. PayPal is left out because it has no import flow yet.
    public static func recordNotice(bank: BankNoticeBank, accountID: UUID, now: Date = FinanceClock.now) {
        guard asksForImport(bank) else { return }
        var states = all()
        var state = states[accountID.uuidString] ?? ImportReminderState(bank: bank.rawValue, lastNotice: now, noticeCount: 0)
        state.bank = bank.rawValue
        state.lastNotice = now
        state.noticeCount += 1
        states[accountID.uuidString] = state
        LinkTable.replaceEncoded(.importReminder, with: states)
    }

    /// Notes a finished statement import of an account, which removes its reminder.
    public static func recordImport(accountID: UUID, now: Date = FinanceClock.now) {
        update { key, _ in key == accountID.uuidString } with: { $0.lastImport = now; $0.noticeCount = 0 }
    }

    /// Notes a finished Trade Republic sync or statement, which removes every Trade Republic reminder.
    public static func recordTradeRepublicSync(now: Date = FinanceClock.now) {
        update { _, state in state.bank == BankNoticeBank.tradeRepublic.rawValue } with: { $0.lastImport = now; $0.noticeCount = 0 }
    }

    /// Closes the reminder of an account until its next notice.
    public static func dismiss(accountID: UUID, now: Date = FinanceClock.now) {
        update { key, _ in key == accountID.uuidString } with: { $0.dismissedAt = now }
    }

    /// The reminders Home shows, newest notice first; none while the setting is off.
    public static func due() -> [ImportReminder] {
        guard isEnabled else { return [] }
        return all()
            .filter { $0.value.isDue }
            .sorted { $0.value.lastNotice > $1.value.lastNotice }
            .compactMap { key, state in
                guard let id = UUID(uuidString: key),
                      let bank = BankNoticeBank(rawValue: state.bank),
                      asksForImport(bank)
                else { return nil }
                return ImportReminder(accountID: id, bank: bank, noticeCount: state.noticeCount)
            }
    }

    /// The stored state of every account, keyed by account ID.
    public static func all() -> [String: ImportReminderState] {
        LinkTable.decoded(.importReminder, as: ImportReminderState.self)
    }

    /// Whether a bank has an import flow Lifify can ask for.
    private static func asksForImport(_ bank: BankNoticeBank) -> Bool {
        bank != .paypal
    }

    /// Changes the states that match and stores them when anything changed.
    private static func update(
        _ matches: (String, ImportReminderState) -> Bool,
        with change: (inout ImportReminderState) -> Void
    ) {
        var states = all()
        var changed = false
        for (key, state) in states where matches(key, state) {
            var updated = state
            change(&updated)
            states[key] = updated
            changed = true
        }
        if changed { LinkTable.replaceEncoded(.importReminder, with: states) }
    }
}
