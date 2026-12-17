import Foundation
import UserNotifications

/// A notice that waits to be planned, with the time it would like and what it is for.
public struct NoticeDraft: Sendable {
    public var id: String
    public var title: String
    public var body: String
    public var wanted: Date
    public var kind: NoticeKind
    public var route: String?
    public var followsDeviceTimeZone: Bool

    /// Creates a draft; a wall-clock draft follows the device time zone by default.
    public init(
        id: String,
        title: String,
        body: String,
        wanted: Date,
        kind: NoticeKind,
        route: String? = nil,
        followsDeviceTimeZone: Bool = true
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.wanted = wanted
        self.kind = kind
        self.route = route
        self.followsDeviceTimeZone = followsDeviceTimeZone
    }
}

/// Lets one planning run at a time and spaces notices that arrive in a burst.
@MainActor
final class NoticeGate {
    static let shared = NoticeGate()
    private var busy = false
    private var waiting: [CheckedContinuation<Void, Never>] = []
    private var nextImmediate = Date.distantPast

    /// Runs the body after every earlier planning run has finished.
    func run(_ body: () async -> Void) async {
        if busy {
            await withCheckedContinuation { waiting.append($0) }
        }
        busy = true
        await body()
        if waiting.isEmpty {
            busy = false
        } else {
            waiting.removeFirst().resume()
        }
    }

    /// Reserves the next free moment for an immediate notice and returns how long to wait.
    func reserveImmediateDelay(now: Date = Date()) -> TimeInterval {
        let result = NoticeSchedule.stagger(now: now, nextFree: nextImmediate)
        nextImmediate = result.nextFree
        return result.delay
    }
}

extension NoticeSchedule {
    /// The time between two notices that react to the person at once.
    public static let immediateSpacing: TimeInterval = 10

    /// Spaces immediate notices so they arrive one by one.
    ///
    /// - Parameters:
    ///   - now: The current time.
    ///   - nextFree: The first moment the last immediate notice has made free.
    /// - Returns: How long this notice waits, and the new first free moment.
    public static func stagger(now: Date, nextFree: Date) -> (delay: TimeInterval, nextFree: Date) {
        let start = max(now, nextFree)
        return (start.timeIntervalSince(now), start.addingTimeInterval(immediateSpacing))
    }
}

extension LififyNotifications {
    /// The content field that holds the kind of a planned notice.
    static let kindKey = "lifify.noticeKind"
    /// The content field that holds the time a planned notice wanted, so a re-plan starts from it.
    static let wantedKey = "lifify.noticeWanted"

    /// Plans drafts together with every notice that is already pending and hands them to the system.
    ///
    /// Pending notices may move so the rules hold across all kinds.
    public static func place(_ drafts: [NoticeDraft]) async {
        await NoticeGate.shared.run { await placeNow(drafts) }
    }

    /// Replaces all pending notices with a prefix by new drafts, planned together with the rest.
    public static func replace(prefix: String, drafts: [NoticeDraft]) async {
        await NoticeGate.shared.run {
            await cancel(idPrefix: prefix)
            await placeNow(drafts)
        }
    }

    /// Plans and delivers without the gate.
    private static func placeNow(_ drafts: [NoticeDraft]) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let now = Date()
        let known = Set(drafts.map(\.id))
        var items = drafts.map { NoticeSchedule.Item(id: $0.id, kind: $0.kind, wanted: $0.wanted) }
        var occupied: [Date] = []
        var movable: [String: UNNotificationRequest] = [:]
        for request in pending where !known.contains(request.identifier) {
            switch classify(request, now: now) {
            case .movable(let item):
                items.append(item)
                movable[item.id] = request
            case .fixed(let dates):
                occupied += dates
            case .ignored:
                break
            }
        }
        let plan = NoticeSchedule.plan(items, occupied: occupied, now: now, calendar: .autoupdatingCurrent)
        for draft in drafts {
            if let time = plan.times[draft.id] { add(draft, at: time) }
        }
        apply(plan, to: movable, center: center)
    }

    /// Moves or removes the pending notices the plan changed.
    private static func apply(_ plan: NoticeSchedule.Plan, to movable: [String: UNNotificationRequest], center: UNUserNotificationCenter) {
        center.removePendingNotificationRequests(withIdentifiers: plan.dropped.filter { movable[$0] != nil })
        for (id, request) in movable {
            guard let time = plan.times[id], let trigger = request.trigger as? UNCalendarNotificationTrigger,
                  let current = trigger.nextTriggerDate(), abs(current.timeIntervalSince(time)) >= 60
            else { continue }
            let parts = NotificationTiming.components(for: time, followsDeviceTimeZone: trigger.dateComponents.timeZone == nil)
            let moved = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            center.add(UNNotificationRequest(identifier: id, content: request.content, trigger: moved), withCompletionHandler: nil)
        }
    }

    /// What a pending request is to the planner.
    private enum PendingRole {
        case movable(NoticeSchedule.Item)
        case fixed([Date])
        case ignored
    }

    /// Sorts a pending request: a daily repeat is fixed, a dated one can move, anything else is left alone.
    private static func classify(_ request: UNNotificationRequest, now: Date) -> PendingRole {
        guard let trigger = request.trigger as? UNCalendarNotificationTrigger,
              let next = trigger.nextTriggerDate()
        else { return .ignored }
        if trigger.repeats {
            let days = (0..<8).compactMap { Calendar.autoupdatingCurrent.date(byAdding: .day, value: $0, to: next) }
            return .fixed(days)
        }
        let info = request.content.userInfo
        let kind = (info[kindKey] as? String).flatMap(NoticeKind.init(rawValue:)) ?? .milestone
        guard kind.placement != .untouched else { return .ignored }
        let stored = (info[wantedKey] as? Double).map(Date.init(timeIntervalSince1970:)) ?? next
        let wanted = kind.placement == .keep && stored <= now ? next : stored
        return .movable(NoticeSchedule.Item(id: request.identifier, kind: kind, wanted: wanted))
    }

    /// Hands one planned draft to the system at its planned time.
    private static func add(_ draft: NoticeDraft, at time: Date) {
        let content = UNMutableNotificationContent()
        content.title = draft.title
        content.body = draft.body
        content.sound = .default
        var info: [String: Any] = [kindKey: draft.kind.rawValue, wantedKey: draft.wanted.timeIntervalSince1970]
        if let route = draft.route { info[NotificationRoute.key] = route }
        content.userInfo = info
        let parts = NotificationTiming.components(for: time, followsDeviceTimeZone: draft.followsDeviceTimeZone)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: draft.id, content: content, trigger: trigger), withCompletionHandler: nil)
    }
}
