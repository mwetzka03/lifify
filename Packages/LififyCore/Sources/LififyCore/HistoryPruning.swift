import Foundation
import SwiftData

/// Writes a property only when the value differs.
///
/// SwiftData records every assignment as a change in the persistent history, even with the same
/// value, and the main context has to work through that history after each save of another
/// context. Skipping equal values keeps the history small and the main thread free.
///
/// - Parameters:
///   - object: The model to change.
///   - keyPath: The property.
///   - value: The new value.
/// - Returns: Whether the property changed.
@discardableResult
public func assignIfChanged<Root: AnyObject, Value: Equatable>(
    _ object: Root,
    _ keyPath: ReferenceWritableKeyPath<Root, Value>,
    _ value: Value
) -> Bool {
    guard object[keyPath: keyPath] != value else { return false }
    object[keyPath: keyPath] = value
    return true
}

/// Encodes values as JSON with sorted keys, so the same value always gives the same text.
///
/// The default encoder writes the keys in a different order in each launch, so a stored text
/// never matched and every launch rewrote it into the database.
public enum StableJSON {
    /// The value as JSON text, or `nil` when it cannot be encoded.
    public static func string<T: Encodable>(_ value: T) -> String? {
        data(value).map { String(decoding: $0, as: UTF8.self) }
    }

    /// The value as JSON data with sorted keys.
    public static func data<T: Encodable>(_ value: T) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try? encoder.encode(value)
    }
}

/// Removes old entries of the persistent history, which SwiftData keeps forever otherwise.
///
/// Nothing in Lifify reads the history; SwiftData only needs its recent entries to keep the
/// app's contexts in step. A long history makes that work slow on the main thread.
public enum HistoryPruning {
    /// How long the history is kept.
    public static let keptDays = 2

    /// Deletes history older than ``keptDays`` on a background context. Needs iOS 18.
    ///
    /// - Parameters:
    ///   - container: The app's container.
    ///   - now: The current time.
    public static func prune(container: ModelContainer, now: Date = .now) async {
        guard #available(iOS 18, macOS 15, *) else { return }
        let cutoff = now.addingTimeInterval(-Double(keptDays) * 86_400)
        await Task.detached(priority: .utility) {
            let context = ModelContext(container)
            var descriptor = HistoryDescriptor<DefaultHistoryTransaction>()
            descriptor.predicate = #Predicate { $0.timestamp < cutoff }
            try? context.deleteHistory(descriptor)
        }.value
    }
}
