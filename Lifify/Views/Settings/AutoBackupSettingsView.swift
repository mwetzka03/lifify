import LififyCore
import LififyHealth
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Picks the folder of the weekly automatic backup, shows its state, and backs up on request.
struct AutoBackupSettingsView: View {
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var workouts: WorkoutStore
    @State private var choosingFolder = false
    /// Bumped after each change, so the texts read the stored state again.
    @State private var revision = 0
    @State private var message: String?

    var body: some View {
        AppForm {
            Section {
                Button {
                    choosingFolder = true
                } label: {
                    Label(
                        AutoBackup.folderName().map { Strings.General.folder($0) } ?? Strings.General.chooseFolder,
                        systemImage: "folder"
                    )
                }
                if AutoBackup.isEnabled {
                    Button {
                        backUpNow()
                    } label: {
                        Label(Strings.General.backUpNow, systemImage: "arrow.up.doc")
                    }
                    Button(role: .destructive) {
                        AutoBackup.turnOff()
                        revision += 1
                    } label: {
                        Label(Strings.General.turnOff, systemImage: "xmark.circle")
                    }
                }
                Text(AutoBackup.statusText())
                    .foregroundStyle(.secondary)
            } header: {
                InfoHeader(Strings.General.folder2, info: Strings.General.onceAWeekWhenTheApp)
            }
        }
        .id(revision)
        .navigationTitle(Strings.General.automaticBackup)
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
            choose(result)
        }
        .alert(Strings.General.lifify, isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    /// Stores the picked folder and writes the first backup into it at once.
    private func choose(_ result: Result<URL, Error>) {
        switch result {
        case let .success(url):
            do {
                try AutoBackup.choose(folder: url)
                backUpNow()
            } catch {
                message = error.localizedDescription
            }
        case let .failure(error):
            message = error.localizedDescription
        }
    }

    /// Writes a backup now, outside the weekly rhythm.
    private func backUpNow() {
        let written = AutoBackup.run(context: context, workoutSnapshot: { try workouts.exportSnapshotData() })
        message = written ? Strings.General.backupSaved : AutoBackup.statusText()
        revision += 1
    }
}
