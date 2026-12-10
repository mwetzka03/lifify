import Foundation
import LififyCore
import SwiftData

/// Moves the link rows of the kinds that became models in schema version 5 into those models.
///
/// It only adds: a record that already exists wins over its old link row, and a link row is
/// deleted only after its record is saved. An interrupted run therefore loses nothing and simply
/// runs again on the next launch. A row whose text was not a valid record in 0.6.0 either (and so
/// was never shown) stays where it is.
@MainActor
enum RecordLinkMigration {
    /// The marker saved once no link row of a moved kind is left.
    static let area = "recordLinks.v5"

    /// The link kinds that moved into their own model.
    static let movedKinds: [LinkKind] = [
        .milestoneLadders, .milestoneReached, .stepBadges, .rebalanceTarget, .derivativeTerms,
        .mealFavorites, .abstinenceRelapses, .abstinenceExceptions, .abstinenceNotices, .customCategories
    ]

    /// Moves every moved kind and marks the move as finished once every save succeeded.
    ///
    /// - Parameter context: The side context the link table writes through.
    static func run(_ context: ModelContext) {
        guard !LegacyDataMigration.isFinished(area, context: context) else { return }
        do {
            for kind in movedKinds where LinkTable.isBridged(kind) {
                try move(kind, context)
            }
            context.insert(DataMigrationRecord(area: area))
            try context.save()
        } catch {
            // The records already saved stay; the next launch moves what is left.
            context.rollback()
        }
    }

    /// Moves the link rows of one kind into its records and deletes the moved rows.
    private static func move(_ kind: LinkKind, _ context: ModelContext) throws {
        let raw = kind.rawValue
        let descriptor = FetchDescriptor<StoredLink>(predicate: #Predicate { $0.kindRaw == raw })
        let rows = try context.fetch(descriptor)
        guard !rows.isEmpty else { return }
        let texts = Dictionary(rows.map { ($0.key, $0.value) }, uniquingKeysWith: { first, _ in first })
        let current = LinkTable.map(kind)
        LinkTable.replace(kind, with: current.merging(texts) { kept, _ in kept })
        // Read the records back from the store, not from memory, so a failed save deletes nothing.
        LinkTable.clearCache()
        let stored = LinkTable.map(kind)
        for row in rows where stored[row.key] != nil {
            context.delete(row)
        }
        try context.save()
    }
}
