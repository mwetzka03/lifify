import Foundation
import LififyCore

/// The folder `iCloud Drive/Lifify`, chosen once in the Files picker.
///
/// The app has no iCloud entitlement, so it keeps a security-scoped bookmark of the folder instead, like
/// the automatic backup. Files are written through a file coordinator, as iCloud Drive expects. Lifify writes
/// `Lifify.box`; Ultron writes into `Eingang`.
@MainActor
enum UltronFolder {
    /// The file Lifify writes.
    static let stateName = "Lifify.box"

    /// Whether a folder is chosen.
    static var isChosen: Bool { AppDefaults.store.data(forKey: UltronSettings.folderKey) != nil }

    /// Remembers the chosen folder; the picker's URL is only readable while its access runs.
    static func choose(_ url: URL) throws {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let bookmark = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
        AppDefaults.store.set(bookmark, forKey: UltronSettings.folderKey)
        AppDefaults.store.removeObject(forKey: UltronSettings.lastErrorKey)
    }

    /// The name of the chosen folder, for the settings.
    static var name: String? { resolved()?.lastPathComponent }

    /// The folder from the stored bookmark, renewing a stale bookmark on the way.
    static func resolved() -> URL? {
        guard let bookmark = AppDefaults.store.data(forKey: UltronSettings.folderKey) else { return nil }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) else { return nil }
        if stale { try? choose(url) }
        return url
    }

    /// Writes `Lifify.box` through a file coordinator. The file is replaced as a whole, so Ultron never reads half of it.
    static func writeState(_ data: Data) throws {
        guard let folder = resolved() else { throw CocoaError(.fileNoSuchFile) }
        let access = folder.startAccessingSecurityScopedResource()
        defer { if access { folder.stopAccessingSecurityScopedResource() } }
        let target = folder.appendingPathComponent(stateName)
        var coordinationError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: target, options: .forReplacing, error: &coordinationError) { url in
            do { try data.write(to: url, options: .atomic) } catch { writeError = error }
        }
        if let error = coordinationError ?? writeError { throw error }
    }

    /// Deletes `Lifify.box`, for "disconnect". A missing folder or file is fine.
    static func removeState() {
        guard let folder = resolved() else { return }
        let access = folder.startAccessingSecurityScopedResource()
        defer { if access { folder.stopAccessingSecurityScopedResource() } }
        let target = folder.appendingPathComponent(stateName)
        var coordinationError: NSError?
        NSFileCoordinator().coordinate(writingItemAt: target, options: .forDeleting, error: &coordinationError) { url in
            try? FileManager.default.removeItem(at: url)
        }
    }
}
