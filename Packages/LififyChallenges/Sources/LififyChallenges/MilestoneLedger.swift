import Foundation
import LififyCore
import SwiftData

/// Keeps the coin bookings of milestone steps in line with the steps reached: one booking per step
/// (per period for ladders that start again each month or year) at today's reward.
///
/// A step can be booked twice when its reached mark was dropped and set again in the same period,
/// as the one-time move of the step ladders to periods did. Bookings carry no ladder ID, so a
/// booking is matched by its title "Milestone: ladder · value" in either language.
@MainActor
public enum MilestoneLedger {
    /// One step booked in one period.
    struct Slot: Hashable {
        let ladder: UUID
        let step: Int
        let period: String?
    }

    /// Removes duplicate step bookings and sets each step with a reached mark to its current reward.
    ///
    /// A step with a reached mark keeps the booking closest to that mark. Bookings of steps without
    /// a mark (paid under earlier rules) only lose their duplicates and keep their amounts.
    ///
    /// - Parameters:
    ///   - ladders: The milestone ladders.
    ///   - context: The database context.
    /// - Returns: How much the wallet changed in coins.
    @discardableResult
    public static func reconcile(ladders: [MilestoneLadder], context: ModelContext) -> Int {
        let groups = bookingsBySlot(ladders: ladders, context: context)
        var change = 0
        for (slot, bookings) in groups {
            guard let ladder = ladders.first(where: { $0.id == slot.ladder }) else { continue }
            let mark = MilestoneStore.reachedEntries(ladder)
                .first { $0.step == slot.step && $0.period == slot.period }?.date
            let kept = keeper(of: bookings, near: mark)
            for booking in bookings where booking !== kept {
                change -= booking.amount
                context.delete(booking)
            }
            if mark != nil {
                let target = MilestoneRules.reward(ladder, step: slot.step).coins
                change += target - kept.amount
                if kept.amount != target { kept.amount = target }
            }
        }
        return change
    }

    /// The booking to keep: the one closest to the reached mark, or the latest without a mark.
    private static func keeper(of bookings: [CoinTransaction], near mark: Date?) -> CoinTransaction {
        if let mark {
            return bookings.min { abs($0.date.timeIntervalSince(mark)) < abs($1.date.timeIntervalSince(mark)) }!
        }
        return bookings.max { $0.date < $1.date }!
    }

    /// The milestone bookings grouped by ladder, step, and period.
    private static func bookingsBySlot(ladders: [MilestoneLadder], context: ModelContext) -> [Slot: [CoinTransaction]] {
        let all = (try? context.fetch(FetchDescriptor<CoinTransaction>(predicate: #Predicate { $0.referenceID == nil }))) ?? []
        var groups: [Slot: [CoinTransaction]] = [:]
        for booking in all {
            guard let slot = slot(of: booking, ladders: ladders) else { continue }
            groups[slot, default: []].append(booking)
        }
        return groups
    }

    /// The slot a booking pays for, read from its title and date; nil for other bookings.
    static func slot(of booking: CoinTransaction, ladders: [MilestoneLadder]) -> Slot? {
        guard let (title, value) = parts(of: booking.title) else { return nil }
        for ladder in ladders where ladder.title == title {
            guard let step = step(named: value, on: ladder) else { continue }
            return Slot(ladder: ladder.id, step: step, period: ladder.isRefreshing ? ladder.periodKey(booking.date) : nil)
        }
        return nil
    }

    /// Ladder title and value text of "Meilenstein: Schritte im Jahr · 1.000.000".
    static func parts(of title: String) -> (String, String)? {
        let prefixes = ["Meilenstein: ", "Milestone: "]
        guard let prefix = prefixes.first(where: title.hasPrefix),
              let separator = title.range(of: " · ", options: .backwards) else { return nil }
        let start = title.index(title.startIndex, offsetBy: prefix.count)
        guard start <= separator.lowerBound else { return nil }
        return (String(title[start..<separator.lowerBound]), String(title[separator.upperBound...]))
    }

    /// The step whose written value is the given text, such as 2_000_000 (cents) for "20.000 €".
    private static func step(named text: String, on ladder: MilestoneLadder) -> Int? {
        let digits = Int(text.filter(\.isNumber))
        guard let digits else { return nil }
        let candidate = ladder.kind.isMoney ? digits * 100 : digits
        return MilestoneFormat.value(candidate, ladder: ladder) == text ? candidate : nil
    }
}

/// The order of the wallet: newest first. Bookings of the same moment, such as several levels
/// paid at once, go from the highest level or step down, so "Level 12" stands above "Level 7".
@MainActor
public enum CoinLedgerOrder {
    /// The bookings, newest first, same-moment ones by level, then by the number in their title.
    public static func sorted(_ bookings: [CoinTransaction]) -> [CoinTransaction] {
        bookings.sorted(by: isBefore)
    }

    /// Whether `lhs` stands above `rhs` in the wallet.
    static func isBefore(_ lhs: CoinTransaction, _ rhs: CoinTransaction) -> Bool {
        if lhs.date != rhs.date { return lhs.date > rhs.date }
        let left = LevelRewards.level(inTitle: lhs.title), right = LevelRewards.level(inTitle: rhs.title)
        if let left, let right, left != right { return left > right }
        return lhs.title.localizedStandardCompare(rhs.title) == .orderedDescending
    }
}
