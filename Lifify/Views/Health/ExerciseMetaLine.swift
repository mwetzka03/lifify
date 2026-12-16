import LififyCore
import LififyHealth
import SwiftUI

/// The fixed color of each muscle group's tile.
enum MuscleTileColor {
    /// The tile color of a catalog muscle; unknown muscles stay gray.
    static func color(for muscle: String) -> Color {
        switch muscle {
        case "pectorals", "serratus anterior": .red
        case "upper back", "latissimus dorsi", "trapezius", "levator scapulae", "erector spinae": .blue
        case "deltoids": .orange
        case "biceps", "triceps", "forearms": .purple
        case "quadriceps", "hamstrings", "calves", "abductors", "adductors": .green
        case "glutes": .pink
        case "abdominals": .yellow
        default: .gray
        }
    }
}

/// The line under an exercise's name: its muscle group as a colored tile, then the rest time.
struct ExerciseMetaLine: View {
    let code: String
    let restSeconds: Int

    var body: some View {
        HStack(spacing: 8) {
            if let muscle = MuscleVolume.primaryMuscle(code: code) {
                let color = MuscleTileColor.color(for: muscle)
                Text(MuscleVolume.name(muscle))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(color)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(color.opacity(0.18), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            Text("\(Strings.Health.rest) \(WorkoutFormat.rest(restSeconds))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}
