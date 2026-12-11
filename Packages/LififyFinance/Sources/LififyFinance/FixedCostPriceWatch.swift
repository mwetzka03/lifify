import Foundation
import LififyCore
import SwiftData

/// Notices when a booking of a fixed cost charges more than the fixed cost plans, such as a
/// subscription that got pricier, and warns once per new price.
@MainActor
public enum FixedCostPriceWatch {
    /// One price rise: the fixed cost, its planned amount, and the new charge, in cents.
    public struct Rise: Equatable {
        public let costID: UUID
        public let name: String
        public let plannedCents: Int
        public let chargedCents: Int
    }

    /// The rises among bookings that were not warned about yet; each new price counts once.
    ///
    /// - Parameters:
    ///   - entries: The bookings to look at, such as those of one import.
    ///   - costs: All fixed costs.
    /// - Returns: The rises, at most one per fixed cost.
    public static func rises(in entries: [LedgerEntry], costs: [FixedCost]) -> [Rise] {
        var found: [UUID: Rise] = [:]
        let warned = LinkTable.map(.priceIncreaseNotice)
        for entry in entries where entry.kind == .expense {
            guard let id = entry.fixedCostID, let cost = costs.first(where: { $0.id == id }), cost.isActive else { continue }
            let charged = abs(entry.amountCents)
            guard charged > cost.amountCents, warned[id.uuidString] != String(charged) else { continue }
            if let known = found[id], known.chargedCents >= charged { continue }
            found[id] = Rise(costID: id, name: cost.name, plannedCents: cost.amountCents, chargedCents: charged)
        }
        return Array(found.values)
    }

    /// Warns about new rises and remembers them, so the same price is not announced again.
    public static func warn(about entries: [LedgerEntry], context: ModelContext) {
        let costs = (try? context.fetch(FetchDescriptor<FixedCost>())) ?? []
        for rise in rises(in: entries, costs: costs) {
            LinkTable.set(.priceIncreaseNotice, key: rise.costID.uuidString, value: String(rise.chargedCents))
            LififyNotifications.send(
                id: "price-\(rise.costID.uuidString)-\(rise.chargedCents)",
                title: L("\(rise.name) will mehr Geld 💸", "\(rise.name) wants more money 💸"),
                body: L(
                    "\(Money.string(cents: rise.chargedCents)) statt \(Money.string(cents: rise.plannedCents)). Noch jeden Cent wert? Sonst Fixkosten anpassen.",
                    "\(Money.string(cents: rise.chargedCents)) instead of \(Money.string(cents: rise.plannedCents)). Still worth every cent? If not, adjust the fixed cost."
                ),
                route: ""
            )
        }
    }
}
