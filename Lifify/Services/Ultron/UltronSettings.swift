import Foundation
import LififyCore

/// What the person set for the Ultron connection, and the state of it on this device.
///
/// The code lives in the Keychain, only on this device. The folder, the switches, and the dates are
/// device state and stay out of backups. The page that shows them is built separately; it uses this type.
@MainActor
enum UltronSettings {
    static let keychainService = "lifify.ultron"
    static let codeAccount = "code"
    /// The bookmark of the folder `iCloud Drive/Lifify`.
    static let folderKey = "lifify.ultron.folder"
    /// The raw names of the areas that are switched on.
    static let areasKey = "lifify.ultron.areas"
    /// Whether Ultron may enter things.
    static let writingKey = "lifify.ultron.allowsWriting"
    /// Seconds since 1970 of the last file Lifify wrote.
    static let lastWrittenKey = "lifify.ultron.lastWritten"
    /// The reason the last write failed, cleared by the next success.
    static let lastErrorKey = "lifify.ultron.lastError"
    /// How many files in `Eingang` could not be opened at the last check (wrong code or damaged).
    static let unreadableKey = "lifify.ultron.unreadable"
    /// The steps of the last full write, so a short update in the background keeps them.
    static let stepsCacheKey = "lifify.ultron.steps"

    /// The plain code, or nil before it was typed in.
    static var code: String? {
        KeychainStore.string(account: codeAccount, service: keychainService)
    }

    /// The code in groups of five, for the settings.
    static var displayCode: String? { code.map(UltronCode.display) }

    /// Stores a typed code. Spaces and dashes are removed and letters made capital.
    ///
    /// - Returns: False when the text is not a valid code; nothing is stored then.
    @discardableResult
    static func setCode(_ typed: String) -> Bool {
        guard let plain = UltronCode.normalized(typed) else { return false }
        KeychainStore.set(plain, account: codeAccount, service: keychainService)
        return true
    }

    /// Whether a code and a folder are set, so Lifify can write.
    static var isConnected: Bool { code != nil && UltronFolder.isChosen }

    /// The areas that are switched on. None at first: the person decides what Ultron may see.
    static var enabledAreas: Set<UltronAreaName> {
        get {
            let raw = AppDefaults.store.stringArray(forKey: areasKey) ?? []
            return Set(raw.compactMap(UltronAreaName.init(rawValue:)))
        }
        set { AppDefaults.store.set(newValue.map(\.rawValue).sorted(), forKey: areasKey) }
    }

    /// Switches one area on or off.
    static func set(_ area: UltronAreaName, enabled: Bool) {
        var areas = enabledAreas
        if enabled { areas.insert(area) } else { areas.remove(area) }
        enabledAreas = areas
    }

    /// Whether Ultron may enter things. Off at first.
    static var allowsWriting: Bool {
        get { AppDefaults.store.bool(forKey: writingKey) }
        set { AppDefaults.store.set(newValue, forKey: writingKey) }
    }

    /// When Lifify last wrote the state.
    static var lastWritten: Date? {
        let seconds = AppDefaults.store.integer(forKey: lastWrittenKey)
        return seconds > 0 ? Date(timeIntervalSince1970: TimeInterval(seconds)) : nil
    }

    /// Why the last write failed.
    static var lastError: String? { AppDefaults.store.string(forKey: lastErrorKey) }

    /// How many entries from Ultron could not be opened at the last check. They stay in the folder.
    static var unreadableEntries: Int { AppDefaults.store.integer(forKey: unreadableKey) }

    /// Cuts the connection: the code, the folder, the file `Lifify.box`, and the dates go.
    /// The switches stay, and so do entries Ultron left in the folder.
    static func disconnect() {
        UltronFolder.removeState()
        KeychainStore.remove(account: codeAccount, service: keychainService)
        [folderKey, lastWrittenKey, lastErrorKey, stepsCacheKey, unreadableKey, UltronNoticeStore.key].forEach { AppDefaults.store.removeObject(forKey: $0) }
    }
}
