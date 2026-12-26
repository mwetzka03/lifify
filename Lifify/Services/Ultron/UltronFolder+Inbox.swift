import Foundation

/// The files Ultron leaves in the sub-folder `Eingang`.
///
/// Lifify reads and deletes them through a file coordinator. A file that iCloud has not downloaded yet shows up
/// as a `.name.box.icloud` placeholder; Lifify asks for the download and takes the file on a later check.
@MainActor
struct UltronFolderInbox: UltronInboxSource {
    /// The sub-folder name.
    static let directoryName = "Eingang"

    /// The names of the readable `.box` files.
    func files() -> [String] {
        guard let folder = UltronFolder.resolved() else { return [] }
        let access = folder.startAccessingSecurityScopedResource()
        defer { if access { folder.stopAccessingSecurityScopedResource() } }
        let inbox = folder.appendingPathComponent(Self.directoryName, isDirectory: true)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: inbox.path)) ?? []
        for name in names where name.hasPrefix(".") && name.hasSuffix(".box.icloud") {
            let real = String(name.dropFirst().dropLast(".icloud".count))
            try? FileManager.default.startDownloadingUbiquitousItem(at: inbox.appendingPathComponent(real))
        }
        return names.filter { $0.hasSuffix(".box") && !$0.hasPrefix(".") }
    }

    /// The bytes of one file, or nil when it cannot be read.
    func read(_ name: String) -> Data? {
        guard let url = url(of: name) else { return nil }
        let access = UltronFolder.resolved()?.startAccessingSecurityScopedResource() ?? false
        defer { if access { UltronFolder.resolved()?.stopAccessingSecurityScopedResource() } }
        var coordinationError: NSError?
        var data: Data?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { readable in
            data = try? Data(contentsOf: readable)
        }
        return data
    }

    /// Deletes one file.
    func remove(_ name: String) {
        guard let url = url(of: name) else { return }
        let access = UltronFolder.resolved()?.startAccessingSecurityScopedResource() ?? false
        defer { if access { UltronFolder.resolved()?.stopAccessingSecurityScopedResource() } }
        var coordinationError: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forDeleting, error: &coordinationError) { deletable in
            try? FileManager.default.removeItem(at: deletable)
        }
    }

    private func url(of name: String) -> URL? {
        guard !name.contains("/") else { return nil }
        return UltronFolder.resolved()?
            .appendingPathComponent(Self.directoryName, isDirectory: true)
            .appendingPathComponent(name)
    }
}
