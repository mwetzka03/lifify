import Foundation
import LififyCore

/// Planned transfers between accounts and how they count in a forecast.
extension FinanceService {
    /// Unreplaced transfer forecasts move cash between today and the target day.
    /// A real transfer assigned in the same period replaces those occurrences and is applied once if it is still in the future.
    static func transferForecastNet(
        accounts: [Account],
        entries: [LedgerEntry],
        from today: Date,
        through target: Date,
        now: Date,
        periods: [ForecastPeriod]
    ) -> Int {
        let scope = Set(accounts.filter { $0.kind != .portfolio && $0.kind != .savingsGroup }.map(\.id))
        guard !scope.isEmpty else { return 0 }
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: today)
        let limit = calendar.startOfDay(for: target)
        guard limit >= start else { return 0 }
        var net = 0
        for forecast in TransferForecastStore.all() where forecast.active {
            let amount = abs(forecast.amountCents)
            for day in plannedDays(of: forecast, from: start, through: limit, target: target)
            where !transferForecastIsReplaced(forecast.id, on: day, periods: periods, entries: entries) {
                net += scopedTransferCents(amount: amount, from: forecast.fromAccountID, to: forecast.toAccountID, scope: scope)
            }
        }
        return net + assignedFutureTransfers(entries, after: now, through: target, scope: scope)
    }

    /// The days a transfer forecast is due between two day starts, without skipped days.
    static func plannedDays(of forecast: TransferForecastRecord, from start: Date, through limit: Date, target: Date) -> [Date] {
        let calendar = Calendar.current
        return CalendarService.nextOccurrences(
            firstDate: forecast.firstDate,
            cadence: forecast.cadence,
            rule: forecast.dueRule,
            day: forecast.dayOfMonth,
            endDate: forecast.endDate,
            through: endOfDay(target)
        )
        .map { calendar.startOfDay(for: $0) }
        .filter { day in
            day >= start && day <= limit && !ForecastSkipStore.isSkipped(.transfer, id: forecast.id, on: day)
        }
    }

    /// Future transfers assigned to a forecast, which replace its planned occurrences.
    static func assignedFutureTransfers(_ entries: [LedgerEntry], after now: Date, through target: Date, scope: Set<UUID>) -> Int {
        var net = 0
        for entry in entries {
            guard entry.kind == .transfer, entry.date > now, entry.date <= endOfDay(target) else { continue }
            guard TransferForecastAssignmentStore.forecastID(for: entry.id) != nil else { continue }
            guard !isPortfolioMovement(entry) else { continue }
            net += scopedTransferCents(amount: abs(entry.amountCents), from: entry.fromAccountID, to: entry.toAccountID, scope: scope)
        }
        return net
    }

    /// Says whether a real booking replaced a planned transfer.
    static func transferForecastIsReplaced(
        _ forecastID: UUID,
        on day: Date,
        periods: [ForecastPeriod],
        entries: [LedgerEntry]
    ) -> Bool {
        let calendar = Calendar.current
        let window: ForecastPeriod
        if let period = periods.first(where: { $0.contains(day) }) {
            window = period
        } else {
            let parts = calendar.dateComponents([.year, .month], from: day)
            let start = calendar.date(from: parts) ?? day
            let end = calendar.date(byAdding: DateComponents(month: 1, day: -1), to: start) ?? day
            window = ForecastPeriod(start: start, end: end)
        }
        if ForecastPeriodLinkStore.covers(.transfer, id: forecastID, entries: entries, period: window) { return true }
        return entries.contains { entry in
            guard TransferForecastAssignmentStore.forecastID(for: entry.id) == forecastID else { return false }
            return window.contains(entry.date)
        }
    }

    /// Returns a transfer's net effect on the accounts in scope.
    static func scopedTransferCents(amount: Int, from: UUID?, to: UUID?, scope: Set<UUID>) -> Int {
        var net = 0
        if let from, scope.contains(from) { net -= amount }
        if let to, scope.contains(to) { net += amount }
        return net
    }

    /// Says whether the booking moves money into or out of a depot.
    static func isPortfolioMovement(_ entry: LedgerEntry) -> Bool {
        if BookingClassification.isSavingsPlan(entry) { return true }
        let prefixes = [
            "Kauf:", "Purchase:", "Buy:",
            "Verkauf:", "Sale:", "Sell:",
            "Sparplan:", "Savings plan:"
        ]
        return prefixes.contains { entry.title.hasPrefix($0) }
    }
}
