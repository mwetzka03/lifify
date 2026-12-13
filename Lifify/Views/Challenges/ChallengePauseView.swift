import LififyChallenges
import LififyCore
import SwiftUI

/// Holiday and sick times in which the streaks pause.
struct ChallengePauseView: View {
    @State private var pauses = ChallengePauseStore.all()
    @State private var edited: ChallengePause?

    var body: some View {
        AppForm {
            Section {
                if pauses.isEmpty {
                    Text(L("Keine Pause eingetragen.", "No pause entered.")).foregroundStyle(.secondary)
                }
                ForEach(pauses) { pause in
                    Button { edited = pause } label: { ChallengePauseRow(pause: pause) }
                        .swipeActions {
                            Button(role: .destructive) { remove(pause) } label: {
                                Label(L("Löschen", "Delete"), systemImage: "trash")
                            }
                        }
                }
                Button(L("Pause eintragen", "Add pause")) {
                    edited = ChallengePause(start: AppClock.now, end: AppClock.now, reason: .holiday)
                }
            } header: {
                InfoHeader(L("Pausen", "Pauses"), info: L(
                    "In einer Pause reißt keine Serie und kein Freeze wird verbraucht; verpasste Tage zählen nicht. Eine Woche, ein Monat oder ein Jahr mit nur einem Pflicht-Haken ist frei, sobald die Pause ihn berührt. Abstinenz und die Schritt-Challenge laufen weiter, die Kalorien-Challenge pausiert.",
                    "During a pause no streak breaks and no freeze is used; missed days do not count. A week, month, or year that asks for a single check-off is free once the pause touches it. Abstinence and the step challenge keep running; the calorie challenge pauses."
                ))
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(L("Urlaub & Krankheit", "Holiday & sick"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $edited) { pause in
            ChallengePauseEditor(pause: pause) { saved in
                ChallengePauseStore.save(saved)
                pauses = ChallengePauseStore.all()
            }
        }
    }

    /// Deletes a pause.
    private func remove(_ pause: ChallengePause) {
        ChallengePauseStore.remove(id: pause.id)
        pauses = ChallengePauseStore.all()
    }
}

/// One pause with its reason and days.
private struct ChallengePauseRow: View {
    let pause: ChallengePause

    var body: some View {
        HStack {
            Label(pause.reason.label, systemImage: pause.reason == .holiday ? "sun.max" : "cross.case")
                .foregroundStyle(.primary)
            Spacer()
            Text("\(AppDate.numeric(pause.start)) – \(AppDate.numeric(pause.end))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

/// Sets a pause's reason and days.
private struct ChallengePauseEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var pause: ChallengePause
    let onSave: (ChallengePause) -> Void

    init(pause: ChallengePause, onSave: @escaping (ChallengePause) -> Void) {
        _pause = State(initialValue: pause)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            AppForm {
                Picker(L("Grund", "Reason"), selection: $pause.reason) {
                    ForEach(ChallengePause.Reason.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                DatePicker(L("Von", "From"), selection: $pause.start, displayedComponents: .date)
                DatePicker(L("Bis", "To"), selection: $pause.end, in: pause.start..., displayedComponents: .date)
            }
            .appGlassList()
            .navigationTitle(L("Pause", "Pause"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Abbrechen", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Speichern", "Save")) {
                        onSave(ChallengePause(id: pause.id, start: pause.start, end: pause.end, reason: pause.reason))
                        dismiss()
                    }
                }
            }
        }
    }
}
