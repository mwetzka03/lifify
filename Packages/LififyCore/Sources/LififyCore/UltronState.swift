import Foundation

/// Any JSON value. Ultron reads names, fields, and actions from the file, so the rows have no fixed shape.
///
/// `null` is only read, never written: an object leaves a null member out, and so does the encoder
/// for every empty field of a row.
public enum JSONValue: Codable, Equatable, Sendable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    public init(from decoder: Decoder) throws {
        let box = try decoder.singleValueContainer()
        if box.decodeNil() {
            self = .null
        } else if let value = try? box.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? box.decode(Double.self) {
            self = .number(value)
        } else if let value = try? box.decode(String.self) {
            self = .string(value)
        } else if let value = try? box.decode([JSONValue].self) {
            self = .array(value)
        } else {
            self = .object(try box.decode([String: JSONValue].self))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var box = encoder.singleValueContainer()
        switch self {
        case .null: try box.encodeNil()
        case .bool(let value): try box.encode(value)
        case .number(let value): try box.encode(value)
        case .string(let value): try box.encode(value)
        case .array(let value): try box.encode(value)
        case .object(let value): try box.encode(value.filter { $0.value != .null })
        }
    }
}

/// `Lifify.box`: what Lifify leaves behind for Ultron. Empty values are left out of the file, never written as null.
public struct UltronState: Codable, Equatable, Sendable {
    /// The format of the file. It is 1.
    public var format: Int
    /// Seconds since 1970, real time and not the developer day.
    public var written: Int
    public var overview: [String: JSONValue]
    public var areas: [String: UltronArea]
    public var actions: [String: UltronAction]
    /// The last 50 results, the newest last.
    public var done: [UltronDone]

    public init(
        format: Int = 1,
        written: Int,
        overview: [String: JSONValue] = [:],
        areas: [String: UltronArea] = [:],
        actions: [String: UltronAction] = [:],
        done: [UltronDone] = []
    ) {
        self.format = format
        self.written = written
        self.overview = overview
        self.areas = areas
        self.actions = actions
        self.done = done
    }

    private enum CodingKeys: String, CodingKey { case format, written, overview, areas, actions, done }

    public init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        format = try box.decode(Int.self, forKey: .format)
        written = try box.decode(Int.self, forKey: .written)
        overview = try box.decodeIfPresent([String: JSONValue].self, forKey: .overview) ?? [:]
        areas = try box.decodeIfPresent([String: UltronArea].self, forKey: .areas) ?? [:]
        actions = try box.decodeIfPresent([String: UltronAction].self, forKey: .actions) ?? [:]
        done = try box.decodeIfPresent([UltronDone].self, forKey: .done) ?? []
    }

    public func encode(to encoder: Encoder) throws {
        var box = encoder.container(keyedBy: CodingKeys.self)
        try box.encode(format, forKey: .format)
        try box.encode(written, forKey: .written)
        if !overview.isEmpty { try box.encode(overview.filter { $0.value != .null }, forKey: .overview) }
        if !areas.isEmpty { try box.encode(areas, forKey: .areas) }
        if !actions.isEmpty { try box.encode(actions, forKey: .actions) }
        if !done.isEmpty { try box.encode(done, forKey: .done) }
    }
}

/// One area of the state, such as `bookings`.
public struct UltronArea: Codable, Equatable, Sendable {
    /// A short sentence with the units, such as "amount in Euro".
    public var about: String
    /// Ultron asks the person before a model reads this area.
    public var ask: Bool
    /// `names` (texts only as placeholders), `open`, or `local` (never leaves the computer).
    public var protect: String
    /// With `names`: the text fields that stay readable, such as the category.
    public var visible: [String]
    public var rows: [[String: JSONValue]]

    public init(about: String, ask: Bool = false, protect: String = "", visible: [String] = [], rows: [[String: JSONValue]] = []) {
        self.about = about
        self.ask = ask
        self.protect = protect
        self.visible = visible
        self.rows = rows
    }

    private enum CodingKeys: String, CodingKey { case about, ask, protect, visible, rows }

    public init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        about = try box.decodeIfPresent(String.self, forKey: .about) ?? ""
        ask = try box.decodeIfPresent(Bool.self, forKey: .ask) ?? false
        protect = try box.decodeIfPresent(String.self, forKey: .protect) ?? ""
        visible = try box.decodeIfPresent([String].self, forKey: .visible) ?? []
        rows = try box.decodeIfPresent([[String: JSONValue]].self, forKey: .rows) ?? []
    }

    public func encode(to encoder: Encoder) throws {
        var box = encoder.container(keyedBy: CodingKeys.self)
        if !about.isEmpty { try box.encode(about, forKey: .about) }
        if ask { try box.encode(ask, forKey: .ask) }
        if !protect.isEmpty { try box.encode(protect, forKey: .protect) }
        if !visible.isEmpty { try box.encode(visible, forKey: .visible) }
        if !rows.isEmpty { try box.encode(rows.map { $0.filter { $0.value != .null } }, forKey: .rows) }
    }
}

/// One thing Ultron may do, such as `add_booking`.
public struct UltronAction: Codable, Equatable, Sendable {
    public var about: String
    public var fields: [String: UltronField]

    public init(about: String, fields: [String: UltronField] = [:]) {
        self.about = about
        self.fields = fields
    }

    private enum CodingKeys: String, CodingKey { case about, fields }

    public init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        about = try box.decodeIfPresent(String.self, forKey: .about) ?? ""
        fields = try box.decodeIfPresent([String: UltronField].self, forKey: .fields) ?? [:]
    }

    public func encode(to encoder: Encoder) throws {
        var box = encoder.container(keyedBy: CodingKeys.self)
        if !about.isEmpty { try box.encode(about, forKey: .about) }
        if !fields.isEmpty { try box.encode(fields, forKey: .fields) }
    }
}

/// One field of an action. `type` is `text`, `number`, `bool`, `date`, `datetime`, or `choice`.
public struct UltronField: Codable, Equatable, Sendable {
    public var type: String
    /// The name in the question to the person, in the app's language.
    public var label: String
    /// For the model only.
    public var about: String
    public var required: Bool
    public var choices: [String]
    /// The choices are names, such as accounts.
    public var names: Bool

    public init(type: String, label: String = "", about: String = "", required: Bool = false, choices: [String] = [], names: Bool = false) {
        self.type = type
        self.label = label
        self.about = about
        self.required = required
        self.choices = choices
        self.names = names
    }

    private enum CodingKeys: String, CodingKey { case type, label, about, required, choices, names }

    public init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        type = try box.decodeIfPresent(String.self, forKey: .type) ?? ""
        label = try box.decodeIfPresent(String.self, forKey: .label) ?? ""
        about = try box.decodeIfPresent(String.self, forKey: .about) ?? ""
        required = try box.decodeIfPresent(Bool.self, forKey: .required) ?? false
        choices = try box.decodeIfPresent([String].self, forKey: .choices) ?? []
        names = try box.decodeIfPresent(Bool.self, forKey: .names) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        var box = encoder.container(keyedBy: CodingKeys.self)
        try box.encode(type, forKey: .type)
        if !label.isEmpty { try box.encode(label, forKey: .label) }
        if !about.isEmpty { try box.encode(about, forKey: .about) }
        if required { try box.encode(required, forKey: .required) }
        if !choices.isEmpty { try box.encode(choices, forKey: .choices) }
        if names { try box.encode(names, forKey: .names) }
    }
}

/// What became of one entry from Ultron. No names and no IBAN in `message`.
public struct UltronDone: Codable, Equatable, Sendable {
    public var id: String
    public var ok: Bool
    public var message: String

    public init(id: String, ok: Bool, message: String) {
        self.id = id
        self.ok = ok
        self.message = message
    }
}

/// `Eingang/<id>.box`: one thing Ultron asks Lifify to do.
public struct UltronEntry: Codable, Equatable, Sendable {
    public var format: Int
    /// The file name without `.box`.
    public var id: String
    /// Seconds since 1970.
    public var created: Int
    public var action: String
    public var data: [String: JSONValue]

    public init(format: Int = 1, id: String, created: Int, action: String, data: [String: JSONValue] = [:]) {
        self.format = format
        self.id = id
        self.created = created
        self.action = action
        self.data = data
    }
}

/// Reads and writes the two kinds of file as encrypted JSON.
public enum UltronFiles {
    /// The JSON of the state with the encoder rules of the file: sorted keys, empty values left out.
    public static func json(_ state: UltronState) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(state)
    }

    /// Encrypts the state for `Lifify.box`.
    public static func seal(_ state: UltronState, code: String) throws -> Data {
        try UltronBox.seal(json(state), code: code, purpose: .state)
    }

    /// Opens `Lifify.box`.
    public static func openState(_ sealed: Data, code: String) throws -> UltronState {
        try JSONDecoder().decode(UltronState.self, from: UltronBox.open(sealed, code: code, purpose: .state))
    }

    /// Encrypts an entry as Ultron does. Lifify itself only opens entries; this is for tests.
    public static func seal(_ entry: UltronEntry, code: String) throws -> Data {
        let json = try JSONEncoder().encode(entry)
        return try UltronBox.seal(json, code: code, purpose: .entry(id: entry.id))
    }

    /// Opens `Eingang/<fileID>.box`. The `id` inside must match the file name.
    ///
    /// - Throws: `UltronBoxError.cannotOpen` when the box does not open or the id does not match.
    public static func openEntry(_ sealed: Data, code: String, fileID: String) throws -> UltronEntry {
        let plain = try UltronBox.open(sealed, code: code, purpose: .entry(id: fileID))
        guard let entry = try? JSONDecoder().decode(UltronEntry.self, from: plain), entry.id == fileID else {
            throw UltronBoxError.cannotOpen
        }
        return entry
    }
}
