import LififyCore
import LififyHealth
import SwiftUI
import UniformTypeIdentifiers

/// The field for the Ultron code, used in the setup and on the connection page.
///
/// Saving writes the state for Ultron at once and tells the parent to read the settings again.
struct UltronCodeSection: View {
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var workouts: WorkoutStore

    /// The header text: the setup step or "Replace code".
    let title: String
    let onChange: () -> Void

    @State private var typedCode = ""
    @State private var codeInvalid = false

    var body: some View {
        Section {
            if UltronSettings.code != nil {
                Label(Strings.General.ultronCodeStored, systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            TextField(Strings.General.ultronCode, text: $typedCode)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .onChange(of: typedCode) { codeInvalid = false }
                .onSubmit(save)
            if codeInvalid {
                Label(Strings.General.ultronCodeInvalid, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }
            Button(Strings.General.save, action: save)
                .disabled(typedCode.trimmingCharacters(in: .whitespaces).isEmpty)
        } header: {
            InfoHeader(title, info: Strings.General.ultronCodeInfo)
        }
    }

    private func save() {
        guard UltronSettings.setCode(typedCode) else {
            codeInvalid = true
            return
        }
        typedCode = ""
        UltronWriter.writeAfterSettingsChange(context: context, workouts: workouts.sessions)
        onChange()
    }
}

/// The folder choice for Ultron, used in the setup and on the connection page.
struct UltronFolderSection: View {
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var workouts: WorkoutStore

    let title: String
    let onChange: () -> Void

    @State private var choosingFolder = false
    @State private var message: String?

    var body: some View {
        Section {
            Button {
                choosingFolder = true
            } label: {
                Label(UltronFolder.name.map { Strings.General.folder($0) } ?? Strings.General.chooseFolder, systemImage: "folder")
            }
        } header: {
            InfoHeader(title, info: Strings.General.ultronFolderInfo)
        }
        .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
            choose(result)
        }
        .alert(Strings.General.lifify, isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    private func choose(_ result: Result<URL, Error>) {
        do {
            try UltronFolder.choose(result.get())
            UltronWriter.writeAfterSettingsChange(context: context, workouts: workouts.sessions)
            onChange()
        } catch {
            message = error.localizedDescription
        }
    }
}

/// "Connection": replace the code, change the folder, or disconnect. Reached from the Ultron page.
struct UltronConnectionView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var confirmingDisconnect = false
    @State private var refresh = 0

    var body: some View {
        AppForm {
            UltronCodeSection(title: Strings.General.ultronReplaceCode) { refresh += 1 }
            UltronFolderSection(title: Strings.General.folder2) { refresh += 1 }
            Section {
                Button(role: .destructive) {
                    confirmingDisconnect = true
                } label: {
                    Label(Strings.General.ultronDisconnect, systemImage: "xmark.circle")
                }
            }
        }
        .id(refresh)
        .navigationTitle(Strings.General.ultronConnection)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(Strings.General.ultronDisconnectQuestion, isPresented: $confirmingDisconnect, titleVisibility: .visible) {
            Button(Strings.General.ultronDisconnect, role: .destructive) {
                UltronSettings.disconnect()
                dismiss()
            }
            Button(Strings.General.cancel, role: .cancel) {}
        } message: {
            Text(Strings.General.ultronDisconnectMessage)
        }
    }
}
