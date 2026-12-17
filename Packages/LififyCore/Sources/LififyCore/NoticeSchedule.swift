import Foundation

/// A span of hours of a day in which notices may arrive, the end excluded.
public struct NoticeWindow: Equatable, Sendable {
    public var startHour: Int
    public var endHour: Int

    /// The usual span: most notices come between 14:00 and 22:00.
    public static let afternoon = NoticeWindow(startHour: 14, endHour: 22)
    /// The whole waking day, for notices with a natural morning time such as a birthday greeting.
    public static let daytime = NoticeWindow(startHour: 6, endHour: 22)
}

/// What a notice is for. The kind decides how the planner may move it.
public enum NoticeKind: String, Sendable, CaseIterable {
    /// The end of a rest in a running workout. Never planned, never moved.
    case restTimer
    /// A notice that answers the person's own action right now. Never planned.
    case reaction
    /// A sport reminder shortly before its calendar event. Keeps its exact time.
    case beforeEvent
    /// A time the person chose (briefing, wrap-up) or the start of a linked event. Kept, but shifted on collisions.
    case userTimed
    /// The warning before a streak breaks. Only useful on its day.
    case streakWarning
    /// The reminder of an open challenge. Only useful on its day.
    case openChallenge
    /// The evening note with the day's figures. Only useful on its day.
    case daySummary
    /// A bonus or review that may wait a day.
    case milestone
    /// A reminder with a natural morning time (contract notice, birthday). May wait a day.
    case reminder

    /// How the planner treats the kind.
    public enum Placement: Sendable {
        /// Not planned at all.
        case untouched
        /// Keeps its wanted time unless a rule is hit.
        case keep
        /// Is spread across the window.
        case spread
    }

    /// How the planner treats the kind.
    public var placement: Placement {
        switch self {
        case .restTimer, .reaction: .untouched
        case .beforeEvent, .userTimed: .keep
        default: .spread
        }
    }

    /// The hours in which a spread notice may arrive.
    public var window: NoticeWindow { self == .reminder ? .daytime : .afternoon }

    /// A higher value is placed first and survives when a day is full.
    public var priority: Int {
        switch self {
        case .streakWarning, .reminder: 3
        case .openChallenge, .milestone: 2
        default: 1
        }
    }

    /// Whether a notice that does not fit its day moves to the next day instead of being dropped.
    public var rollsOver: Bool { self == .milestone || self == .reminder }
}

/// Plans the delivery times of all pending notices together, so they arrive one by one.
///
/// Rules: no notice between 00:00 and 06:00; at least 30 minutes between two notices and
/// at most two within any 60 minutes, across every kind; most notices in 14:00 to 22:00.
/// The planner is pure: it reads no clock and no notification center.
public enum NoticeSchedule {
    /// The hours without notices.
    public static let quietHours = 0..<6
    /// The least time between two notices.
    public static let minimumGap: TimeInterval = 30 * 60
    /// The most notices within one rolling hour.
    public static let perHour = 2
    /// How many days a notice that rolls over may wait.
    public static let rolloverDays = 2

    /// One notice to place.
    public struct Item: Equatable, Sendable {
        public var id: String
        public var kind: NoticeKind
        public var wanted: Date

        public init(id: String, kind: NoticeKind, wanted: Date) {
            self.id = id
            self.kind = kind
            self.wanted = wanted
        }
    }

    /// The outcome: a delivery time for each placed notice and the ids that were dropped.
    public struct Plan: Equatable, Sendable {
        public var times: [String: Date] = [:]
        public var dropped: [String] = []
    }

    /// Places all notices.
    ///
    /// - Parameters:
    ///   - items: The notices of every kind that wait for delivery.
    ///   - occupied: Times already taken by notices the planner cannot move, such as a daily repeat.
    ///   - now: The current time; nothing is placed before it.
    ///   - calendar: The calendar whose zone defines the hours.
    /// - Returns: One time per notice that fits, and the ids that do not.
    public static func plan(_ items: [Item], occupied: [Date] = [], now: Date, calendar: Calendar) -> Plan {
        var placer = Placer(placed: occupied, now: now, calendar: calendar)
        var plan = Plan()
        let order = { (a: Item, b: Item) in a.wanted == b.wanted ? a.id < b.id : a.wanted < b.wanted }
        let planned = items.filter { $0.kind.placement != .untouched }
        for item in planned.filter({ $0.kind == .beforeEvent }).sorted(by: order) {
            placeExact(item, with: &placer, into: &plan)
        }
        for item in planned.filter({ $0.kind == .userTimed }).sorted(by: order) {
            record(placer.keep(item.wanted), for: item, with: &placer, into: &plan)
        }
        let spread = planned.filter { $0.kind.placement == .spread }.sorted {
            $0.kind.priority == $1.kind.priority ? order($0, $1) : $0.kind.priority > $1.kind.priority
        }
        for item in spread {
            record(placer.spread(item), for: item, with: &placer, into: &plan)
        }
        return plan
    }

    /// A sport reminder keeps its exact minute; when that minute is quiet or gone it is shifted like a user time.
    private static func placeExact(_ item: Item, with placer: inout Placer, into plan: inout Plan) {
        let time = placer.isUsable(item.wanted) ? item.wanted : placer.keep(item.wanted)
        record(time, for: item, with: &placer, into: &plan)
    }

    /// Stores a placed time or notes the notice as dropped.
    private static func record(_ time: Date?, for item: Item, with placer: inout Placer, into plan: inout Plan) {
        guard let time else {
            plan.dropped.append(item.id)
            return
        }
        placer.placed.append(time)
        plan.times[item.id] = time
    }
}

/// Keeps the times placed so far and tests new ones against the rules.
private struct Placer {
    var placed: [Date]
    let now: Date
    let calendar: Calendar
    private let step = NoticeSchedule.minimumGap

    /// Whether a time is in the future and outside the quiet hours.
    func isUsable(_ time: Date) -> Bool {
        time > now.addingTimeInterval(60) && !NoticeSchedule.quietHours.contains(calendar.component(.hour, from: time))
    }

    /// Whether a time respects the gap and the hourly cap next to everything placed.
    func fits(_ time: Date) -> Bool {
        guard isUsable(time), placed.allSatisfy({ abs($0.timeIntervalSince(time)) >= NoticeSchedule.minimumGap }) else { return false }
        let all = (placed + [time]).sorted()
        guard let index = all.firstIndex(of: time) else { return false }
        let cap = NoticeSchedule.perHour
        return !(max(0, index - cap)...index).contains { start in
            start + cap < all.count && all[start + cap].timeIntervalSince(all[start]) < 3600
        }
    }

    /// Keeps a wanted time, or moves it later in steps of the minimum gap, skipping the quiet hours.
    func keep(_ wanted: Date) -> Date? {
        guard wanted > now else { return nil }
        for offset in 0..<96 {
            let time = wanted.addingTimeInterval(Double(offset) * step)
            if fits(time) { return time }
        }
        return nil
    }

    /// Finds the free time nearest to the wanted time of day, inside the window of the kind.
    func spread(_ item: NoticeSchedule.Item) -> Date? {
        let start = calendar.startOfDay(for: max(item.wanted, calendar.startOfDay(for: now)))
        let days = item.kind.rollsOver ? NoticeSchedule.rolloverDays + 1 : 1
        for offset in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { continue }
            if let time = nearest(to: item.wanted, on: day, window: item.kind.window) { return time }
        }
        return nil
    }

    /// Searches outwards from the target in both directions within the window of one day.
    private func nearest(to wanted: Date, on day: Date, window: NoticeWindow) -> Date? {
        guard let from = calendar.date(bySettingHour: window.startHour, minute: 0, second: 0, of: day),
              let until = calendar.date(bySettingHour: window.endHour, minute: 0, second: 0, of: day),
              let clock = calendar.date(bySettingHour: calendar.component(.hour, from: wanted),
                                        minute: calendar.component(.minute, from: wanted), second: 0, of: day)
        else { return nil }
        let target = min(max(clock, from), until.addingTimeInterval(-60))
        for offset in 0..<48 {
            for sign in [1.0, -1.0] where offset > 0 || sign > 0 {
                let time = target.addingTimeInterval(sign * Double(offset) * step)
                if time >= from, time < until, fits(time) { return time }
            }
        }
        return nil
    }
}
