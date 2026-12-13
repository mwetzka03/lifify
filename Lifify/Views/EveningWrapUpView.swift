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
    @State private var rating = DayRating(dayKey: AppClock.now.dayKey, mood: nil, energy: nil)

    var body: some View {
        NavigationStack {
            AppForm {
                Section {
                    content
                } header: {
                    Text(L("Schritt \(step.rawValue + 1) von \(Step.allCases.count)", "Step \(step.rawValue + 1) of \(Step.allCases.count)"))
                }
            }
            .navigationTitle(L("Tagesabschluss", "Evening wrap-up"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Schließen", "Close")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(step == .rating ? L("Fertig", "Done") : L("Weiter", "Next"), action: advance)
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
            Text(L("Alle Challenges von heute sind erledigt.", "All of today's challenges are done.")).foregroundStyle(.secondary)
        }
        ForEach(open) { challenge in
            Button {
                _ = SiriActions.checkOff(id: challenge.id, context: context)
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
            Text(L("Keine Zuordnung wartet.", "No assignment is waiting.")).foregroundStyle(.secondary)
        } else {
            Button(L("Zuordnungen prüfen", "Check assignments"), systemImage: "checklist") { reviewing = true }
        }
    }

    /// Today's meals, with a way to add the missing ones.
    @ViewBuilder
    private var mealStep: some View {
        let meals = MealLog.all().filter { $0.dayKey == NutritionPlan.dayKey(AppClock.now) }
        if meals.isEmpty {
            Text(L("Heute ist noch keine Mahlzeit eingetragen.", "No meal is logged today yet.")).foregroundStyle(.secondary)
        }
        ForEach(meals) { meal in
            LabeledContent(meal.title, value: meal.status == .draft ? L("Entwurf", "Draft") : "\(Int(meal.amount(.calories).rounded())) kcal")
        }
        Button(L("Mahlzeit nachtragen", "Add a meal"), systemImage: "fork.knife") {
            dismiss()
            onOpenNutrition()
        }
    }

    /// Mood and energy, each from 1 to 5.
    @ViewBuilder
    private var ratingStep: some View {
        ratingRow(L("Stimmung", "Mood"), value: $rating.mood, info: L(
            "Wie ging es dir heute, von 1 (sehr schlecht) bis 5 (sehr gut)? Ein zweiter Tipp auf dieselbe Zahl nimmt sie zurück. Die Werte bleiben auf dem Gerät und fließen nur in die Erkenntnisse im Profil ein, z. B. ob deine Stimmung an Trainingstagen höher ist.",
            "How did you feel today, from 1 (very bad) to 5 (very good)? Tapping the same number again clears it. The values stay on the device and only feed the insights in the profile, such as whether your mood is higher on training days."))
        ratingRow(L("Energie", "Energy"), value: $rating.energy, info: L(
            "Wie viel Energie hattest du heute, von 1 (sehr wenig) bis 5 (sehr viel)? Auch dieser Wert fließt nur in die Erkenntnisse im Profil ein.",
            "How much energy did you have today, from 1 (very little) to 5 (a lot)? This value also only feeds the insights in the profile."))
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
        open = SiriActions.openChallenges(context: context).filter(SiriActions.canCheckOff)
        sources = AssignmentInbox.waitingSources(context: context)
        if let stored = DayRatingStore.rating(on: rating.dayKey) { rating = stored }
    }
}
