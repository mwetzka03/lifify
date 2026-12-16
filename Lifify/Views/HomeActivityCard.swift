import LififyCore
import LififyHealth
import SwiftData
import SwiftUI

/// Steps and planned trainings of the day selected in the home calendar.
///
/// Both follow the calendar: the trainings come from its events and their linked plans, so a
/// moved or deleted event changes this card too. In month mode the steps also show the month's
/// total and daily average. Both parts share one heading style and spacing.
struct HomeActivityCard: View {
    let day: Date
    let mode: HomeCalendarMode
    @EnvironmentObject private var workouts: WorkoutStore
    @Query private var events: [ChallengeCalendarEvent]
    @AppStorage(AppleHealthSync.enabledKey) private var healthEnabled = false
    @State private var steps = HealthSummary()

    var body: some View {
        let start = Calendar.current.startOfDay(for: day)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start
        let trainings = TrainingAgenda.items(events: events, plans: workouts.plans, sessions: workouts.sessions, from: start, to: end)
        if healthEnabled || !trainings.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                if healthEnabled { stepsRow }
                if healthEnabled && !trainings.isEmpty { Divider() }
                if !trainings.isEmpty { trainingRows(trainings) }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .appGlassCard(radius: 18)
            .loadsSteps(into: $steps)
        }
    }

    /// The steps of the selected day; in month mode with the month's total and daily average below.
    private var stepsRow: some View {
        let figures = HomeSteps.figures(steps.steps, selected: day, mode: mode, now: .now)
        return VStack(alignment: .trailing, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                ActivityHeading(title: Strings.Health.steps, symbol: "figure.walk")
                Spacer()
                Text(figures.day.formatted())
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .rollingNumber(figures.day)
            }
            if let total = figures.monthTotal {
                let average = figures.monthAverage.map { " · Ø \($0.formatted()) \(Strings.Health.perDay)" } ?? ""
                Text("\(Strings.General.month): \(total.formatted())\(average)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// The trainings the calendar plans in the range.
    private func trainingRows(_ items: [TrainingAgendaItem]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ActivityHeading(title: Strings.General.workouts, symbol: "figure.strengthtraining.traditional")
            ForEach(items.prefix(8)) { item in
                HStack {
                    Text(AppDate.time(item.date))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 58, alignment: .leading)
                    Text(item.planName)
                    Spacer()
                    Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                        .appAccentForeground()
                }
            }
        }
    }
}

/// The heading of a part of the activity card, the same for steps and trainings. The symbol
/// sits in a fixed-width slot, so both titles start at the same edge however wide their symbols are.
private struct ActivityHeading: View {
    let title: String
    let symbol: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .frame(width: 22, alignment: .center)
            Text(title)
        }
        .font(.subheadline.weight(.semibold))
    }
}

/// Loads the step history from Apple Health while the app is in front.
private struct StepLoader: ViewModifier {
    @Binding var summary: HealthSummary
    @AppStorage(AppleHealthSync.enabledKey) private var isEnabled = false
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content.task(id: "\(isEnabled)\(scenePhase == .active)") {
            guard isEnabled, scenePhase == .active else { return }
            summary = await AppleHealthSync.summary() ?? HealthSummary()
        }
    }
}

extension View {
    /// Keeps a step summary filled from Apple Health.
    func loadsSteps(into summary: Binding<HealthSummary>) -> some View {
        modifier(StepLoader(summary: summary))
    }
}
