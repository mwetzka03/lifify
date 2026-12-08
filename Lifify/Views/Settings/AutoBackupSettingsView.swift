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
                        AutoBackup.folderName().map { L("Ordner: \($0)", "Folder: \($0)") } ?? L("Ordner wählen", "Choose folder"),
                        systemImage: "folder"
                    )
                }
                if AutoBackup.isEnabled {
                    Button {
                        backUpNow()
                    } label: {
                        Label(L("Jetzt sichern", "Back up now"), systemImage: "arrow.up.doc")
                    }
                    Button(role: .destructive) {
                        AutoBackup.turnOff()
                        revision += 1
                    } label: {
                        Label(L("Ausschalten", "Turn off"), systemImage: "xmark.circle")
                    }
                }
            } footer: {
                Text(AutoBackup.statusText())
            }
            Section {
                Text(L(
                    "Lifify legt einmal pro Woche eine volle Sicherung in diesen Ordner, beim Öffnen der App. Wähle einen Ordner in iCloud Drive, dann lädt iOS die Datei hoch. Die vier neuesten automatischen Dateien bleiben, ältere werden entfernt; andere Dateien im Ordner bleiben unberührt. Fotos sind nicht enthalten. Wiederherstellen geht wie bei jeder Sicherung unter Daten.",
                    "Once a week, when the app opens, Lifify puts a full backup into this folder. Choose a folder in iCloud Drive and iOS uploads the file. The four newest automatic files stay, older ones are removed; other files in the folder stay untouched. Photos are not included. Restore it like any backup under Data."
                ))
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .id(revision)
        .navigationTitle(L("Automatische Sicherung", "Automatic backup"))
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
            choose(result)
        }
        .alert(L("Lifify", "Lifify"), isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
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
        message = written ? L("Sicherung gespeichert.", "Backup saved.") : AutoBackup.statusText()
        revision += 1
    }
}
