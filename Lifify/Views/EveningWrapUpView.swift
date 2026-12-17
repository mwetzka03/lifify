import LififyChallenges
import LififyCore
import LififyFinance
import LififyHealth
import SwiftData
import SwiftUI

/// The evening wrap-up: open challenges, waiting assignments, today's meals, and the day's rating.
///
/// Each step can be skipped; nothing is required.
struct EveningWrapUpView: View {
    /// The steps in their order.
    private enum Step: Int, CaseIterable {
        case challenges, assignments, meals, rating
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    /// Opens the nutrition board after the wrap-up closes.
    let onOpenNutrition: () -> Void
    @State private var step = Step.challenges
    @State private var open: [ChallengeItem] = []
    @State private var sources: [AssignmentInbox.Source] = []
    @State private var reviewing = false
    /// The day the wrap-up is about: the evening's day, also after midnight until 03:00.
    private let day = EveningWrapUp.targetDay(at: AppClock.now) ?? Calendar.current.startOfDay(for: AppClock.now)
    @State private var rating: DayRating

    init(onOpenNutrition: @escaping () -> Void) {
        self.onOpenNutrition = onOpenNutrition
        let day = EveningWrapUp.targetDay(at: AppClock.now) ?? Calendar.current.startOfDay(for: AppClock.now)
        _rating = State(initialValue: DayRating(dayKey: day.dayKey, mood: nil, energy: nil))
    }

    var body: some View {
        NavigationStack {
            AppForm {
                Section {
                    content
                } header: {
                    Text(Strings.General.stepOf(step.rawValue + 1, Step.allCases.count))
                }
            }
            .navigationTitle(Strings.General.eveningWrapUp)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.General.close) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(step == .rating ? Strings.General.done2 : Strings.General.next, action: advance)
                }
            }
            .onAppear(perform: load)
            .sheet(isPresented: $reviewing, onDismiss: load) { AssignmentReviewView(sources: sources) }
        }
    }

    /// The current step's content.
    @ViewBuilder
    private var content: some View {
        switch step {
        case .challenges: challengeStep
        case .assignments: assignmentStep
        case .meals: mealStep
        case .rating: ratingStep
        }
    }

    /// Today's challenges that are still open and may be checked by hand.
    @ViewBuilder
    private var challengeStep: some View {
        if open.isEmpty {
            Text(Strings.General.allOfTodaySChallengesAre).foregroundStyle(.secondary)
        }
        ForEach(open) { challenge in
            Button {
                _ = SiriActions.checkOff(id: challenge.id, context: context, now: day)
                load()
            } label: {
                Label(challenge.title, systemImage: "circle").foregroundStyle(.primary)
            }
        }
    }

    /// The bookings from imports and notices that wait to be looked at.
    @ViewBuilder
    private var assignmentStep: some View {
        if sources.isEmpty {
            Text(Strings.General.noAssignmentIsWaiting).foregroundStyle(.secondary)
        } else {
            Button(Strings.General.checkAssignments, systemImage: "checklist") { reviewing = true }
        }
    }

    /// Today's meals, with a way to add the missing ones.
    @ViewBuilder
    private var mealStep: some View {
        let meals = MealLog.all().filter { $0.dayKey == day.dayKey }
        if meals.isEmpty {
            Text(Strings.General.noMealIsLoggedTodayYet).foregroundStyle(.secondary)
        }
        ForEach(meals) { meal in
            LabeledContent(meal.title, value: meal.status == .draft ? Strings.General.draft : "\(Int(meal.amount(.calories).rounded())) kcal")
        }
        Button(Strings.General.addAMeal, systemImage: "fork.knife") {
            dismiss()
            onOpenNutrition()
        }
    }

    /// Mood and energy, each from 1 to 5.
    @ViewBuilder
    private var ratingStep: some View {
        ratingRow(Strings.General.mood, value: $rating.mood, info: Strings.General.howDidYouFeelTodayFrom)
        ratingRow(Strings.General.energy, value: $rating.energy, info: Strings.General.howMuchEnergyDidYouHave)
    }

    /// One rating as five bubbles; tapping the chosen one again clears it.
    private func ratingRow(_ title: String, value: Binding<Int?>, info: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Text(title).font(.subheadline.weight(.semibold))
                InfoButton(text: info)
            }
            HStack(spacing: 8) {
                ForEach(Array(DayRating.range), id: \.self) { number in
                    Button { value.wrappedValue = value.wrappedValue == number ? nil : number } label: {
                        ChoiceBubble(title: "\(number)", selected: value.wrappedValue == number)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// Goes to the next step, or saves the rating and closes after the last.
    private func advance() {
        guard let next = Step(rawValue: step.rawValue + 1) else {
            DayRatingStore.set(DayRating(dayKey: rating.dayKey, mood: rating.mood, energy: rating.energy))
            dismiss()
            return
        }
        step = next
    }

    /// Reads the open challenges, the waiting assignments, and today's rating.
    private func load() {
        open = SiriActions.openChallenges(context: context, now: day).filter(SiriActions.canCheckOff)
        sources = AssignmentInbox.waitingSources(context: context)
        if let stored = DayRatingStore.rating(on: rating.dayKey) { rating = stored }
    }
}
