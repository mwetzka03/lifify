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
                Label(Strings.Health.muscleGroupsThisWeek, systemImage: "figure.strengthtraining.functional")
                if lines.isEmpty {
                    Text(Strings.Health.noSetThisWeekYet).foregroundStyle(.secondary)
                }
                ForEach(lines) { line in
                    HStack {
                        Text(MuscleVolume.name(line.muscle))
                        Spacer()
                        Text(Strings.Health.sets(line.sets, WorkoutProgress.volumeText(line.volumeKg)))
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
        let list = untrained.prefix(4).map { Strings.Health.days(MuscleVolume.name($0.muscle), $0.days) }
        return Strings.Health.notTrainedForAWhile(list.joined(separator: ", "))
    }
}
