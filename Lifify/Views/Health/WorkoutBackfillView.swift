import LififyChallenges
import LififyCore
import LififyHealth
import SwiftData
import SwiftUI

/// Adds a training afterwards: day, start, and length, with the plan's current values or one's own.
///
/// Saving books it like a finished training: the calendar event moves or is created, the linked
/// challenge is checked for that day, and the streak follows from that check.
struct WorkoutBackfillView: View {
    let plan: WorkoutPlan
    @EnvironmentObject private var store: WorkoutStore
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var start: Date
    @State private var minutes: Int
    @State private var usesPlanValues = true
    @State private var exercises: [WorkoutSessionExercise]

    /// Starts an hour before now with the plan's current values.
    init(plan: WorkoutPlan, sessions: [WorkoutSession]) {
        self.plan = plan
        let usual = WorkoutBackfill.usualMinutes(of: plan, sessions: sessions)
        _minutes = State(initialValue: usual)
        _start = State(initialValue: Date.now.addingTimeInterval(-TimeInterval(usual * 60)))
        _exercises = State(initialValue: WorkoutSession(plan: plan).exercises)
    }

    var body: some View {
        NavigationStack {
            AppForm {
                Section {
                    DatePicker(L("Beginn", "Start"), selection: $start, in: ...Date.now)
                    Stepper("\(L("Dauer", "Length")): \(minutes) min", value: $minutes, in: 5...300, step: 5)
                }
                Section {
                    Toggle(L("Standardwerte übernehmen", "Use the usual values"), isOn: $usesPlanValues)
                } header: {
                    InfoHeader(L("Sätze", "Sets"), info: L(
                        "Übernimmt Gewichte und Wiederholungen, wie sie der Plan gerade zeigt; sie folgen den letzten Trainings. Ausgeschaltet trägst du jeden Satz selbst ein.",
                        "Takes weights and repetitions as the plan shows them now; they follow the last trainings. Turned off, you enter each set yourself."
                    ))
                }
                if !usesPlanValues {
                    ForEach($exercises) { $exercise in
                        Section(ExerciseName.formatted(exercise.name)) {
                            ForEach(Array($exercise.sets.enumerated()), id: \.element.id) { index, $set in
                                setRow(index: index, set: $set)
                            }
                        }
                    }
                }
            }
            .navigationTitle(L("Training nachtragen", "Add past workout"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Abbrechen", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Speichern", "Save"), action: save)
                }
            }
        }
    }

    /// One set with weight and repetitions; zero repetitions leave it out.
    private func setRow(index: Int, set: Binding<WorkoutSessionSet>) -> some View {
        HStack {
            Text("\(L("Satz", "Set")) \(index + 1)")
            Spacer()
            TextField("kg", value: set.weightKg, format: .number.precision(.fractionLength(0...2)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 70)
            Text("kg ×").foregroundStyle(.secondary)
            TextField("Wdh.", value: set.reps, format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 44)
        }
        .monospacedDigit()
    }

    /// Books the training and lets the calendar, the challenge, and Apple Health follow.
    private func save() {
        let session = WorkoutBackfill.session(
            plan: plan,
            start: start,
            minutes: minutes,
            exercises: usesPlanValues ? nil : exercises
        )
        store.save(session: session)
        let sessions = store.sessions
        Task {
            await WorkoutCalendarSync.apply(session: session, context: context, sessions: sessions)
            await AppleHealthSync.export(session)
        }
        dismiss()
    }
}
