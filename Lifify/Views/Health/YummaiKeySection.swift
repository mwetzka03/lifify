import LififyCore
import LififyHealth
import SwiftUI

/// The Yummai key in the Health settings.
///
/// The key stays in the Keychain under `YummaiKey.account`, whatever page shows it, so a key stored
/// before the field moved here is still found. It is never shown again after saving.
struct YummaiKeySection: View {
    @State private var hasKey = YummaiKey.isStored
    @State private var typedKey = ""

    var body: some View {
        Section {
            if hasKey {
                Label(Strings.General.yummaiKeyStored, systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            SecureField(Strings.General.yummaiKey, text: $typedKey)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .onSubmit(save)
            Button(Strings.General.save, action: save)
                .disabled(typedKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            if hasKey {
                Button(Strings.General.delete, role: .destructive) {
                    YummaiKey.clear()
                    hasKey = YummaiKey.isStored
                }
            }
        } header: {
            InfoHeader(Strings.General.yummaiKey, info: Strings.General.yummaiKeyInfo)
        }
        .appGlassRow()
    }

    /// An empty field keeps the stored key; deleting has its own button.
    private func save() {
        guard !typedKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        YummaiKey.save(typedKey)
        typedKey = ""
        hasKey = YummaiKey.isStored
    }
}
