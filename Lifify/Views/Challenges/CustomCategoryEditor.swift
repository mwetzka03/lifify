import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftUI

/// Creates or edits a custom category.
struct CustomCategoryEditor: View {
    let existing: CustomChallengeCategory?
    var onSave: (CustomChallengeCategory) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var separate: Bool

    init(existing: CustomChallengeCategory?, onSave: @escaping (CustomChallengeCategory) -> Void) {
        self.existing = existing
        self.onSave = onSave
        _name = State(initialValue: existing?.name ?? "")
        _separate = State(initialValue: existing?.separate ?? false)
    }

    var body: some View {
        NavigationStack {
            AppForm {
                Section {
                    TextField(Strings.General.name, text: $name)
                    Toggle(isOn: $separate) {
                        SettingLabel(title: Strings.Challenges.showSeparately, detail: Strings.Challenges.separateMeansTheCategoryGetsIts)
                    }
                }
                .appGlassRow()
            }
            .appGlassList()
            .navigationTitle(Strings.General.category)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.General.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.General.save2) { save() }
                        .disabled(trimmedName.isEmpty)
                }
            }
        }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Saves the category.
    private func save() {
        guard !trimmedName.isEmpty else { return }
        if let existing {
            ChallengeCategoryStore.update(id: existing.id, name: trimmedName, separate: separate)
            onSave(CustomChallengeCategory(id: existing.id, name: trimmedName, separate: separate))
        } else if let created = ChallengeCategoryStore.add(name: trimmedName, separate: separate) {
            onSave(created)
        }
        dismiss()
    }
}
