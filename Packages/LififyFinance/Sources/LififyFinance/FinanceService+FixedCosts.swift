import Foundation
import LififyCore

/// The charges of fixed costs: when they are due, which bookings pay them, and what is still open.
extension FinanceService {
    /// Lists charges of fixed costs with their paid state.
    public static func scheduledCharges(
        costs: [FixedCost],
        entries: [LedgerEntry],
        from: Date,
        through: Date
    ) -> [ScheduledCharge] {
        let calendar = Calendar.current
        return fixedOccurrences(costs: costs, from: from, through: through).map { item in
            let day = calendar.startOfDay(for: item.date)
            return ScheduledCharge(
                id: "\(item.costID.uuidString)-\(day.dayKey)",
                date: day,
                amount: item.amount,
                title: item.title,
                costID: item.costID,
                isPaid: matchingExpense(item, entries: entries) != nil
            )
        }
        .sorted { $0.date < $1.date }
    }

    /// Bookings tied to a fixed cost: stored link, fixed-cost id, or the same-day automatic match.
    public static func assignedBookings(for cost: FixedCost, entries: [LedgerEntry]) -> [LedgerEntry] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: FinanceClock.now)
        var matched: [UUID: LedgerEntry] = [:]
        for entry in entries {
            if ForecastMatchRejectionStore.isRejected(costID: cost.id, entryID: entry.id) { continue }
            if entry.fixedCostID == cost.id {
                matched[entry.id] = entry
                continue
            }
            if let link = ForecastPeriodLinkStore.link(for: entry.id), link.kind == .fixed, link.id == cost.id {
                matched[entry.id] = entry
            }
        }
        let start = calendar.startOfDay(for: cost.firstChargeDate)
        if start <= today {
            for charge in scheduledCharges(costs: [cost], entries: entries, from: start, through: today) {
                let occurrence = (date: charge.date, amount: charge.amount, title: charge.title, costID: charge.costID)
                if let entry = matchingExpense(occurrence, entries: entries) {
                    matched[entry.id] = entry
                }
            }
        }
        return matched.values.sorted { $0.date > $1.date }
    }

    /// The next scheduled dates, including ones a booking already covers.
    public static func upcomingCharges(for cost: FixedCost, entries: [LedgerEntry], limit: Int = 3) -> [ScheduledCharge] {
        guard cost.isActive, limit > 0 else { return [] }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: FinanceClock.now)
        guard let horizon = calendar.date(byAdding: .year, value: 2, to: today) else { return [] }
        return Array(
            scheduledCharges(costs: [cost], entries: entries, from: today, through: horizon)
                .filter { !ForecastSkipStore.isSkipped(.fixed, id: cost.id, on: $0.date) }
                .prefix(limit)
        )
    }

    /// Returns the next open charge of a cost.
    public static func nextChargeDate(for cost: FixedCost, entries: [LedgerEntry]) -> Date? {
        guard cost.isActive else { return nil }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: FinanceClock.now)
        guard let horizon = calendar.date(byAdding: .year, value: 2, to: today) else { return nil }
        return scheduledCharges(costs: [cost], entries: entries, from: today, through: horizon)
            .first { !$0.isPaid }?
            .date
    }

    /// Counts the open charges of a cost.
    public static func openChargeCount(
        for cost: FixedCost,
        entries: [LedgerEntry],
        from: Date,
        through: Date
    ) -> Int {
        guard cost.isActive else { return 0 }
        return scheduledCharges(costs: [cost], entries: entries, from: from, through: through)
            .filter { !$0.isPaid }
            .count
    }

    /// Lists fixed cost due dates in a period.
    static func fixedOccurrences(
        costs: [FixedCost],
        from: Date,
        through: Date
    ) -> [(date: Date, amount: Int, title: String, costID: UUID)] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: from)
        let end = calendar.startOfDay(for: through)
        var result: [(date: Date, amount: Int, title: String, costID: UUID)] = []
        for cost in costs {
            let dates = occurrenceDates(for: cost, from: start, through: end)
            for date in dates {
                let day = calendar.startOfDay(for: date)
                guard day >= start, day <= end else { continue }
                result.append((
                    date: day,
                    amount: abs(cost.amountCents),
                    title: cost.name,
                    costID: cost.id
                ))
            }
        }
        return result
    }

    /// Lists the due dates of one cost.
    static func occurrenceDates(for cost: FixedCost, from: Date, through: Date) -> [Date] {
        let calendar = Calendar.current
        if SavingsPlanFixedCosts.isSavingsCost(cost) {
            let lower = calendar.startOfDay(for: cost.firstChargeDate)
            let start = max(calendar.startOfDay(for: from), lower)
            let month = cost.cadence == .yearly ? calendar.component(.month, from: cost.firstChargeDate) : nil
            return CalendarService.savingsPlanDates(
                cadence: cost.cadence,
                from: start,
                through: through,
                endDate: cost.endChargeDate,
                yearlyMonth: month
            )
        }
        return CalendarService.nextOccurrences(
            firstDate: cost.firstChargeDate,
            cadence: cost.cadence,
            rule: cost.dueRule,
            day: cost.dayOfMonth,
            endDate: cost.endChargeDate,
            through: endOfDay(through)
        )
    }

    /// Finds the booking that pays a charge.
    static func matchingExpense(
        _ occurrence: (date: Date, amount: Int, title: String, costID: UUID),
        entries: [LedgerEntry]
    ) -> LedgerEntry? {
        ExpenseDayIndex.candidates(on: occurrence.date, in: entries).first { entry in
            if ForecastMatchRejectionStore.isRejected(costID: occurrence.costID, entryID: entry.id) { return false }
            if entry.fixedCostID == occurrence.costID { return true }
            let sameAmount = abs(entry.amountCents) == occurrence.amount
            if entry.kind == .transfer {
                guard sameAmount, SavingsPlanFixedCosts.isManagedName(occurrence.title) else { return false }
                let planName = SavingsPlanFixedCosts.planName(inFixedCostName: occurrence.title)
                return !planName.isEmpty && entry.title.localizedCaseInsensitiveContains(planName)
            }
            let title = occurrence.title
            let sameTitle = !title.isEmpty && (
                entry.title.localizedCaseInsensitiveContains(title) ||
                title.localizedCaseInsensitiveContains(entry.title)
            )
            return sameAmount && sameTitle
        }
    }

    /// Sums the booked amounts of fixed cost occurrences.
    static func bookedFixedAmount(
        occurrences: [(date: Date, amount: Int, title: String, costID: UUID)],
        entries: [LedgerEntry],
        from: Date,
        through: Date
    ) -> Int {
        let start = Calendar.current.startOfDay(for: from)
        let end = endOfDay(through)
        var used = Set<UUID>()
        var total = 0
        for occurrence in occurrences {
            guard let match = matchingExpense(occurrence, entries: entries),
                  match.date >= start, match.date <= end, used.insert(match.id).inserted else { continue }
            total += abs(match.amountCents)
        }
        for entry in entries where entry.kind == .expense && entry.fixedCostID != nil && entry.date >= start && entry.date <= end {
            guard used.insert(entry.id).inserted else { continue }
            total += abs(entry.amountCents)
        }
        for entry in entries where BookingClassification.isSavingsPlan(entry) && entry.date >= start && entry.date <= end {
            guard used.insert(entry.id).inserted else { continue }
            total += abs(entry.amountCents)
        }
        return total
    }
}
