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
                    Text(Strings.Challenges.noPauseEntered).foregroundStyle(.secondary)
                }
                ForEach(pauses) { pause in
                    Button { edited = pause } label: { ChallengePauseRow(pause: pause) }
                        .swipeActions {
                            Button(role: .destructive) { remove(pause) } label: {
                                Label(Strings.General.delete, systemImage: "trash")
                            }
                        }
                }
                Button(Strings.Challenges.addPause) {
                    edited = ChallengePause(start: AppClock.now, end: AppClock.now, reason: .holiday)
                }
            } header: {
                InfoHeader(Strings.Challenges.pauses, info: Strings.Challenges.duringAPauseNoStreakBreaks)
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(Strings.Challenges.holidaySick)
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
                Picker(Strings.Challenges.reason, selection: $pause.reason) {
                    ForEach(ChallengePause.Reason.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                DatePicker(Strings.General.from, selection: $pause.start, displayedComponents: .date)
                DatePicker(Strings.Challenges.to, selection: $pause.end, in: pause.start..., displayedComponents: .date)
            }
            .appGlassList()
            .navigationTitle(Strings.Challenges.pause)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.General.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.General.save2) {
                        onSave(ChallengePause(id: pause.id, start: pause.start, end: pause.end, reason: pause.reason))
                        dismiss()
                    }
                }
            }
        }
    }
}
