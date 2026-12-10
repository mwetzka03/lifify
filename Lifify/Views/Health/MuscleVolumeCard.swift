import LififyCore
import LififyHealth
import SwiftUI

/// This week's sets and volume per muscle group, with a note on muscles not trained for a while.
struct MuscleVolumeCard: View {
    @EnvironmentObject private var store: WorkoutStore

    var body: some View {
        let now = AppClock.now
        let lines = MuscleVolume.week(of: now, sessions: store.sessions, muscles: ExerciseCatalog.muscles(code:))
        let untrained = MuscleVolume.untrained(sessions: store.sessions, muscles: ExerciseCatalog.muscles(code:), now: now)
        if !lines.isEmpty || !untrained.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Label(L("Muskelgruppen diese Woche", "Muscle groups this week"), systemImage: "figure.strengthtraining.functional")
                if lines.isEmpty {
                    Text(L("Diese Woche noch kein Satz.", "No set this week yet.")).foregroundStyle(.secondary)
                }
                ForEach(lines) { line in
                    HStack {
                        Text(MuscleVolume.name(line.muscle))
                        Spacer()
                        Text(L("\(line.sets) Sätze · \(WorkoutProgress.volumeText(line.volumeKg))", "\(line.sets) sets · \(WorkoutProgress.volumeText(line.volumeKg))"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
                if !untrained.isEmpty {
                    Text(note(untrained))
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .appGlassCard(radius: 18)
        }
    }

    /// The muscles not trained for two weeks or longer.
    private func note(_ untrained: [(muscle: String, days: Int)]) -> String {
        let list = untrained.prefix(4).map { L("\(MuscleVolume.name($0.muscle)) (\($0.days) Tage)", "\(MuscleVolume.name($0.muscle)) (\($0.days) days)") }
        return L("Lange nicht trainiert: \(list.joined(separator: ", ")).", "Not trained for a while: \(list.joined(separator: ", ")).")
    }
}
