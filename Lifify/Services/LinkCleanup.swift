import Foundation
import LififyChallenges
import LififyCore
import LififyFinance
import SwiftData

/// Removes link rows and records whose owning record no longer exists, such as the difficulty
/// of a deleted challenge or the refund link of a deleted booking.
///
/// Only kinds whose key names exactly one model are cleaned. A kind whose key can name several
/// models (icons, for example) stays as it is, so nothing that still belongs somewhere is lost.
/// When the owners cannot be read, nothing is removed.
@MainActor
enum LinkCleanup {
    /// The link kinds keyed by the ID of one model, with how to read the IDs of that model.
    private static let owners: [(kinds: [LinkKind], ids: (ModelContext) throws -> Set<String>)] = [
        ([.refund, .incomeEntry, .debtRepayment], { try ids(LedgerEntry.self, \.id, in: $0) }),
        ([.splitShare], { try ids(DebtEntry.self, \.id, in: $0) }),
        ([.challengeDifficulty, .eventOffer, .reminderSync, .challengeDuration, .challengeActual,
          .abstinenceDifficulty, .abstinenceAwarded], { try ids(ChallengeItem.self, \.id, in: $0) }),
        ([.challengeMembers, .challengePlanned], { try ids(ChallengeCalendarEvent.self, \.id, in: $0) }),
        ([.rewardPolicy, .rewardTiming, .abstinenceRewardLink], { try ids(RewardItem.self, \.id, in: $0) }),
        ([.priceIncreaseNotice], { try ids(FixedCost.self, \.id, in: $0) }),
        ([.importReminder], { try ids(Account.self, \.id, in: $0) })
    ]

    /// Set when the main context saved a deletion; the next debounced pass then cleans up.
    private static var deletionPending = false
    private static var observer: NSObjectProtocol?
    private static weak var observedContext: ModelContext?

    /// Removes every orphaned link and record.
    ///
    /// - Parameter context: The context the screens insert into, so records not saved yet count as present.
    /// - Returns: How many links and records were removed.
    @discardableResult
    static func run(context: ModelContext) -> Int {
        deletionPending = false
        var removed = 0
        for owner in owners {
            guard let present = try? owner.ids(context) else { continue }
            for kind in owner.kinds { removed += removeOrphans(kind, keeping: present) }
        }
        removed += removeOrphanedRefundTargets(context)
        if let costs = try? ids(FixedCost.self, \.id, in: context) { removed += ContractTermsStore.keep(costs) }
        removed += removeOrphanedRecords(context)
        if removed > 0 { AppDefaults.clearCaches() }
        return removed
    }

    /// Runs the clean-up when a deletion was saved since the last pass.
    static func runIfDeleted(context: ModelContext) {
        guard deletionPending else { return }
        run(context: context)
    }

    /// Watches the main context for saved deletions. Calling it again for the same context has no effect.
    static func observeDeletions(in context: ModelContext) {
        guard observedContext !== context else { return }
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observedContext = context
        observer = NotificationCenter.default.addObserver(forName: ModelContext.didSave, object: context, queue: .main) { note in
            let deleted = note.userInfo?[ModelContext.NotificationKey.deletedIdentifiers.rawValue] as? [PersistentIdentifier]
            guard let deleted, !deleted.isEmpty else { return }
            MainActor.assumeIsolated { deletionPending = true }
        }
    }

    /// Drops the entries of a kind whose key is not among the present IDs.
    private static func removeOrphans(_ kind: LinkKind, keeping present: Set<String>) -> Int {
        let values = LinkTable.map(kind)
        let kept = values.filter { present.contains($0.key) }
        guard kept.count != values.count else { return 0 }
        LinkTable.replace(kind, with: kept)
        return values.count - kept.count
    }

    /// A refund link also goes when the booking it refunds is gone, a split share when its
    /// expense is gone, and a repayment link when its debt is gone.
    private static func removeOrphanedRefundTargets(_ context: ModelContext) -> Int {
        var removed = 0
        if let entries = try? ids(LedgerEntry.self, \.id, in: context) {
            removed += removeOrphanedTargets(.refund, keeping: entries) { $0 }
            removed += removeOrphanedTargets(.splitShare, keeping: entries) { String($0.prefix { $0 != "|" }) }
        }
        if let debts = try? ids(DebtEntry.self, \.id, in: context) {
            removed += removeOrphanedTargets(.debtRepayment, keeping: debts) { $0 }
        }
        return removed
    }

    /// Drops the entries of a kind whose value no longer names a present record.
    ///
    /// - Parameters:
    ///   - kind: The link kind.
    ///   - present: The IDs that still exist.
    ///   - target: Reads the target ID out of a stored value.
    /// - Returns: How many entries were removed.
    private static func removeOrphanedTargets(_ kind: LinkKind, keeping present: Set<String>, target: (String) -> String) -> Int {
        let values = LinkTable.map(kind)
        let kept = values.filter { present.contains(target($0.value)) }
        guard kept.count != values.count else { return 0 }
        LinkTable.replace(kind, with: kept)
        return values.count - kept.count
    }

    /// Drops reached steps of removed ladders and abstinence entries of deleted challenges.
    private static func removeOrphanedRecords(_ context: ModelContext) -> Int {
        var removed = 0
        let ladders = Set(MilestoneStore.all().map(\.id.uuidString))
        let steps = RecordTable.map(StoredMilestoneStep.self)
        let keptSteps = steps.filter { ladders.contains(String($0.key.prefix { $0 != "|" })) }
        if keptSteps.count != steps.count {
            RecordTable.replace(StoredMilestoneStep.self, with: keptSteps)
            removed += steps.count - keptSteps.count
        }
        guard let challenges = try? ids(ChallengeItem.self, \.id, in: context) else { return removed }
        removed += removeOrphans(.abstinenceRelapses, keeping: challenges)
        removed += removeOrphans(.abstinenceExceptions, keeping: challenges)
        return removed
    }

    /// The IDs of all rows of a model as text.
    private static func ids<Model: PersistentModel>(
        _ type: Model.Type,
        _ id: KeyPath<Model, UUID>,
        in context: ModelContext
    ) throws -> Set<String> {
        var descriptor = FetchDescriptor<Model>()
        descriptor.propertiesToFetch = [id]
        return Set(try context.fetch(descriptor).map { $0[keyPath: id].uuidString })
    }
}
