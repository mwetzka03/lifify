import Foundation
import LififyCore

/// Expenses and transfers by day, in their original order. One forecast asks this thousands of times.
/// It holds the array it indexed, and unsaved edits skip the index.
@MainActor
public enum ExpenseDayIndex {
    private static var indexed: [LedgerEntry] = []
    private static var generation = -1
    private static var byDay: [Date: [LedgerEntry]] = [:]

    /// Returns the bookings of a day from an index.
    public static func candidates(on date: Date, in entries: [LedgerEntry]) -> [LedgerEntry] {
        let calendar = Calendar.current
        if entries.first?.modelContext?.hasChanges == true {
            return entries.filter {
                ($0.kind == .expense || $0.kind == .transfer) && calendar.isDate($0.date, inSameDayAs: date)
            }
        }
        let current = ModelChangeCounter.value
        if generation != current || !sameArray(indexed, entries) {
            indexed = entries
            generation = current
            byDay = [:]
            for entry in entries where entry.kind == .expense || entry.kind == .transfer {
                byDay[calendar.startOfDay(for: entry.date), default: []].append(entry)
            }
        }
        return byDay[calendar.startOfDay(for: date)] ?? []
    }

    /// Compares two booking lists by identity.
    private static func sameArray(_ lhs: [LedgerEntry], _ rhs: [LedgerEntry]) -> Bool {
        guard lhs.count == rhs.count else { return false }
        return lhs.withUnsafeBufferPointer { left in
            rhs.withUnsafeBufferPointer { right in left.baseAddress == right.baseAddress }
        }
    }
}

/// One finance period.
public struct ForecastPeriod: Equatable, Identifiable {
    public var start: Date
    public var end: Date
    public var id: String { "\(start.dayKey)|\(end.dayKey)" }

    /// The day the depot is valued on for this period: today in the running period, so planned
    /// savings-plan buys still ahead are listed but not counted; the last day otherwise, so a
    /// future period counts every forecast and a past one its closing state.
    public func depotValuationDay(now: Date = FinanceClock.now) -> Date {
        contains(now) ? now : end
    }

    /// Says whether the period ended before today. Such a period has no forecasts left, so the
    /// finance view leaves out its forecast section.
    public func isPast(now: Date = FinanceClock.now) -> Bool {
        Calendar.current.startOfDay(for: end) < Calendar.current.startOfDay(for: now)
    }

    /// Says whether the date lies in the period.
    public func contains(_ date: Date) -> Bool {
        let day = Calendar.current.startOfDay(for: date)
        return day >= Calendar.current.startOfDay(for: start) && day <= Calendar.current.startOfDay(for: end)
    }

    public init(start: Date, end: Date) {
        self.start = start
        self.end = end
    }
}

/// All calculated figures of one period.
public struct PeriodForecast {
    public var netWorth: Int
    public var income: Int
    public var expenses: Int
    public var startBalance: Int
    public var endBalance: Int
    public var remainingFixed: Int
    public var remainingVariable: Int
    public var biasApplied: Int
    public var biasPlanned: Int
    public var bookedIncome: Int
    public var bookedExpenses: Int
    public var bookedFixed: Int
    public var bookedVariable: Int
    public var openIncome: Int
    public var openExpenses: Int
    public var events: [ForecastLine]
    /// The forecast interest payouts inside the period, empty while the switch is off.
    public var interest: [DividendForecastPayment] = []
    public var realDifference: Int { bookedIncome - bookedExpenses }
    public var balanceChange: Int { endBalance - startBalance }

    public init(netWorth: Int, income: Int, expenses: Int, startBalance: Int, endBalance: Int, remainingFixed: Int, remainingVariable: Int, biasApplied: Int, biasPlanned: Int, bookedIncome: Int, bookedExpenses: Int, bookedFixed: Int, bookedVariable: Int, openIncome: Int, openExpenses: Int, events: [ForecastLine]) {
        self.netWorth = netWorth
        self.income = income
        self.expenses = expenses
        self.startBalance = startBalance
        self.endBalance = endBalance
        self.remainingFixed = remainingFixed
        self.remainingVariable = remainingVariable
        self.biasApplied = biasApplied
        self.biasPlanned = biasPlanned
        self.bookedIncome = bookedIncome
        self.bookedExpenses = bookedExpenses
        self.bookedFixed = bookedFixed
        self.bookedVariable = bookedVariable
        self.openIncome = openIncome
        self.openExpenses = openExpenses
        self.events = events
    }
}

/// One planned or booked line of a period.
public struct ForecastLine: Identifiable {
    public var id: String
    public var date: Date
    public var title: String
    public var amountCents: Int

    public init(id: String, date: Date, title: String, amountCents: Int) {
        self.id = id
        self.date = date
        self.title = title
        self.amountCents = amountCents
    }
}

/// One due charge of a fixed cost.
public struct ScheduledCharge: Identifiable {
    public var id: String
    public var date: Date
    public var amount: Int
    public var title: String
    public var costID: UUID
    public var isPaid: Bool

    public init(id: String, date: Date, amount: Int, title: String, costID: UUID, isPaid: Bool) {
        self.id = id
        self.date = date
        self.amount = amount
        self.title = title
        self.costID = costID
        self.isPaid = isPaid
    }
}

/// One entry of a forecast list.
public struct ForecastListItem: Identifiable {
    /// The source of a forecast entry.
    public enum Kind {
        case income(IncomeForecast)
        case expense(UUID)
        case transfer(TransferForecastRecord)
        case variable(UUID)
        case shopping(UUID)
    }

    public var id: String
    public var title: String
    public var date: Date
    public var signedCents: Int
    public var kind: Kind
    /// A booking already covers this date, manually or automatically. The row stays visible.
    public var settled: Bool = false

    public var fixedCostID: UUID? {
        if case .expense(let id) = kind { return id }
        return nil
    }

    public var sourceID: UUID {
        switch kind {
        case .income(let forecast): forecast.id
        case .expense(let id), .variable(let id), .shopping(let id): id
        case .transfer(let forecast): forecast.id
        }
    }

    public var refKind: ForecastRefKind {
        switch kind {
        case .income: .income
        case .expense: .fixed
        case .transfer: .transfer
        case .variable: .variable
        case .shopping: .shopping
        }
    }

    public init(id: String, title: String, date: Date, signedCents: Int, kind: Kind, settled: Bool = false) {
        self.id = id
        self.title = title
        self.date = date
        self.signedCents = signedCents
        self.kind = kind
        self.settled = settled
    }
}
