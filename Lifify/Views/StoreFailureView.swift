import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Shown when the database of a finished app cannot be opened. Nothing is moved until the person restores.
struct StoreFailureView: View {
    let error: Error
    let onRecovered: (ModelContainer) -> Void
    @State private var choosingBackup = false
    @State private var restoreError: String?

    var body: some View {
        ContentUnavailableView {
            Label(Strings.General.dataStoreUnavailable, systemImage: "externaldrive.badge.exclamationmark")
        } description: {
            VStack(spacing: 8) {
                Text(Strings.General.yourDataWasNotChangedYou)
                Text(error.localizedDescription)
                    .font(.caption)
            }
        } actions: {
            Button(Strings.General.restoreBackup) {
                choosingBackup = true
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .fileImporter(isPresented: $choosingBackup, allowedContentTypes: [.json]) { result in
            restore(result)
        }
        .alert(Strings.General.restoreFailed, isPresented: Binding(
            get: { restoreError != nil },
            set: { if !$0 { restoreError = nil } }
        )) {
            Button("OK") { restoreError = nil }
        } message: {
            Text(restoreError ?? "")
        }
    }

    /// Restores the chosen backup.
    private func restore(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            onRecovered(try StoreRecoveryService.recover(from: Data(contentsOf: url)))
        } catch {
            restoreError = error.localizedDescription
        }
    }
}
