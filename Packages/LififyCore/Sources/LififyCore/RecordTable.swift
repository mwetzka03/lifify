import Foundation
import SwiftData

/// A stored model that keeps one record of a domain value under a unique key.
///
/// Records with their own life (milestone ladders, badges, knock-out terms, …) are stored this way
/// since schema version 5. Before, each was one JSON or text value in the link table.
public protocol KeyedRecord: PersistentModel {
    /// The domain value the row stands for.
    associatedtype Value: Equatable

    /// The unique key of the row, the same key the record had as a link row.
    var recordKey: String { get }
    /// The domain value of the row.
    var value: Value { get }

    /// Creates a row for a value.
    init(key: String, value: Value)
    /// Writes a changed value into the row.
    func update(to value: Value)
}

/// A keyed record that had one link row per record in 0.6.0, with the same key.
///
/// Backups keep that link layout, so the conversion here is how old and new backups are read
/// and written, and how the migration to version 5 moves the rows.
public protocol LinkCompatibleRecord: KeyedRecord {
    /// The link kind the records were stored under.
    static var linkKind: LinkKind { get }
    /// The value as link text.
    static func linkText(_ value: Value) -> String?
    /// The value read from link text, or `nil` when the text is not a valid record.
    static func value(fromLinkText text: String, key: String) -> Value?
}

extension LinkCompatibleRecord where Value: Codable {
    /// Codable values are stored as JSON text, as `LinkTable.encoded` did.
    public static func linkText(_ value: Value) -> String? {
        (try? JSONEncoder().encode(value)).map { String(decoding: $0, as: UTF8.self) }
    }

    /// Decodes the JSON text of a link row.
    public static func value(fromLinkText text: String, key: String) -> Value? {
        try? JSONDecoder().decode(Value.self, from: Data(text.utf8))
    }
}

/// One element of a list that 0.6.0 kept as one JSON array per owner, such as the relapses of
/// an abstinence challenge. Each element is now its own row; `position` keeps the order.
public struct ListedRecord<Element: Equatable>: Equatable {
    /// The key of the list the element belongs to, such as the challenge ID or "all".
    public var owner: String
    /// The place of the element in its list.
    public var position: Int
    /// The element itself.
    public var element: Element

    public init(owner: String, position: Int, element: Element) {
        self.owner = owner
        self.position = position
        self.element = element
    }
}

/// Reads and writes keyed records. Reads come from memory after the first load, like the link table.
@MainActor
public enum RecordTable {
    private static var cache: [ObjectIdentifier: Any] = [:]

    /// Drops the in-memory copies.
    public static func clearCache() {
        cache = [:]
    }

    /// Returns all records of a type by key.
    public static func map<Row: KeyedRecord>(_ type: Row.Type) -> [String: Row.Value] {
        if let values = cache[ObjectIdentifier(type)] as? [String: Row.Value] { return values }
        let rows = LififyDatabase.rows(FetchDescriptor<Row>())
        let values = Dictionary(rows.map { ($0.recordKey, $0.value) }, uniquingKeysWith: { first, _ in first })
        cache[ObjectIdentifier(type)] = values
        return values
    }

    /// Replaces all records of a type and writes only what changed.
    public static func replace<Row: KeyedRecord>(_ type: Row.Type, with values: [String: Row.Value]) {
        let current = map(type)
        guard current != values else { return }
        cache[ObjectIdentifier(type)] = values
        LinkTable.noteChange()
        guard let context = LififyDatabase.sideContext else { return }
        let rows = (try? context.fetch(FetchDescriptor<Row>())) ?? []
        var seen = Set<String>()
        for row in rows {
            if let value = values[row.recordKey], !seen.contains(row.recordKey) {
                if row.value != value { row.update(to: value) }
                seen.insert(row.recordKey)
            } else {
                context.delete(row)
            }
        }
        for (key, value) in values where !seen.contains(key) {
            context.insert(Row(key: key, value: value))
        }
        LififyDatabase.saveSide()
    }

    /// Sets or removes one record.
    public static func set<Row: KeyedRecord>(_ type: Row.Type, key: String, value: Row.Value?) {
        var values = map(type)
        values[key] = value
        replace(type, with: values)
    }

    /// The listed records of a type, grouped by owner and in their stored order.
    public static func lists<Row: KeyedRecord, Element>(_ type: Row.Type) -> [String: [Element]]
    where Row.Value == ListedRecord<Element> {
        Dictionary(grouping: map(type).values, by: \.owner)
            .mapValues { $0.sorted { $0.position < $1.position }.map(\.element) }
    }

    /// Replaces all listed records of a type from lists by owner.
    ///
    /// - Parameters:
    ///   - type: The row type.
    ///   - lists: The elements of each owner in order.
    ///   - key: The unique row key of an element.
    public static func replaceLists<Row: KeyedRecord, Element>(
        _ type: Row.Type,
        with lists: [String: [Element]],
        key: (String, Element) -> String
    ) where Row.Value == ListedRecord<Element> {
        var values: [String: ListedRecord<Element>] = [:]
        for (owner, elements) in lists {
            for (position, element) in elements.enumerated() {
                values[key(owner, element)] = ListedRecord(owner: owner, position: position, element: element)
            }
        }
        replace(type, with: values)
    }

    /// Lets the link table read and write a kind through its record type, so backups, restores,
    /// and older callers keep working with the link layout of 0.6.0.
    public static func bridge<Row: LinkCompatibleRecord>(_ type: Row.Type) {
        LinkTable.bridge(Row.linkKind, LinkBridge(
            read: {
                map(type).compactMapValues { Row.linkText($0) }
            },
            write: { texts in
                replace(type, with: Dictionary(uniqueKeysWithValues: texts.compactMap { key, text in
                    Row.value(fromLinkText: text, key: key).map { (key, $0) }
                }))
            }
        ))
    }
}

extension RecordTable {
    /// Bridges a kind that 0.6.0 kept as one JSON array per owner, such as relapses per challenge.
    ///
    /// - Parameters:
    ///   - type: The row type of one element.
    ///   - kind: The link kind the arrays were stored under.
    public static func bridgeLists<Row: KeyedRecord, Element: Codable & Identifiable>(_ type: Row.Type, kind: LinkKind)
    where Row.Value == ListedRecord<Element> {
        LinkTable.bridge(kind, LinkBridge(
            read: {
                lists(type).compactMapValues { elements in
                    (try? JSONEncoder().encode(elements)).map { String(decoding: $0, as: UTF8.self) }
                }
            },
            write: { texts in
                let decoded = texts.compactMapValues { try? JSONDecoder().decode([Element].self, from: Data($0.utf8)) }
                replaceLists(type, with: decoded, key: listKey)
            }
        ))
    }

    /// The unique row key of a listed element: its owner and its own ID.
    public static func listKey<Element: Identifiable>(_ owner: String, _ element: Element) -> String {
        "\(owner)|\(element.id)"
    }
}

/// How the link table reaches a kind that moved into its own model.
public struct LinkBridge {
    /// All entries of the kind in the link layout.
    public let read: @MainActor () -> [String: String]
    /// Replaces all entries of the kind from the link layout.
    public let write: @MainActor ([String: String]) -> Void

    public init(read: @escaping @MainActor () -> [String: String], write: @escaping @MainActor ([String: String]) -> Void) {
        self.read = read
        self.write = write
    }
}
