import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftUI

/// Searches the exercise catalog.
struct ExerciseSearchView: View {
    @Environment(\.dismiss) private var dismiss
    var suggestions: [WorkoutExerciseInfo] = []
    var onPick: (WorkoutExerciseInfo) -> Void
    @State private var query = ""
    @State private var manualName = ""

    private var results: [CatalogExercise] {
        ExerciseCatalog.search(query)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField(ExerciseSearchCopy.nameField, text: $manualName)
                    Button(ExerciseSearchCopy.create) {
                        let name = manualName.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !name.isEmpty else { return }
                        onPick(WorkoutExerciseInfo(
                            id: UUID().uuidString,
                            code: "MANUAL-\(UUID().uuidString)",
                            name: ExerciseName.formatted(name),
                            detail: "",
                            muscle: ""
                        ))
                        dismiss()
                    }
                    .disabled(manualName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } header: {
                    Text(Strings.Health.customExercise)
                }
                .appGlassRow()
                if query.isEmpty, !suggestions.isEmpty {
                    Section {
                        ForEach(suggestions) { exercise in
                            Button {
                                onPick(exercise)
                                dismiss()
                            } label: {
                                HStack(spacing: 12) {
                                    ExerciseArtwork(code: exercise.code, name: exercise.name, side: 56)
                                    Text(ExerciseName.formatted(exercise.name))
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(.vertical, 2)
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        Text(Strings.Health.suggestedExercises)
                    }
                    .appGlassRow()
                }
                Section {
                    if results.isEmpty {
                        Text(Strings.Health.noMatches)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(results) { exercise in
                        HStack(spacing: 12) {
                            ExerciseArtwork(code: exercise.exerciseId, name: exercise.name, side: 72)
                            Button {
                                onPick(ExerciseCatalog.info(for: exercise))
                                dismiss()
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(exercise.name)
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    if !exercise.muscleSummary.isEmpty {
                                        Text(exercise.muscleSummary)
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } header: {
                    Text(Strings.Health.database)
                }
                .appGlassRow()
            }
            .appGlassList()
            .navigationTitle(Strings.Health.searchExercise)
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: Strings.Health.nameForExampleBenchPress)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.General.close) { dismiss() }
                }
            }
        }
    }
}

/// Texts of the search.
enum ExerciseSearchCopy {
    static var create: String { Strings.Health.createExercise }
    static var nameField: String { Strings.Health.exerciseName }
}
