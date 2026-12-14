import LififyCore
import LififyHealth
import SwiftUI

/// Plans the meals of a week and puts their ingredients on the shopping list.
struct MealPlanView: View {
    @Environment(\.modelContext) private var context
    @State private var weekDay = AppClock.now
    @State private var meals: [PlannedMeal] = []
    @State private var edited: PlannedMeal?
    @State private var message: String?

    var body: some View {
        let days = MealPlanStore.weekDays(of: weekDay)
        List {
            Section {
                weekBar(days)
            }
            .appGlassRow()
            ForEach(days, id: \.self) { key in
                daySection(key)
            }
            Section {
                Button(Strings.Health.addIngredientsToTheShoppingList, systemImage: "cart.badge.plus") {
                    addToShopping(days)
                }
                .disabled(MealPlanShopping.ingredients(of: meals).isEmpty)
            } footer: {
                Text(message ?? Strings.Health.equalIngredientsAreMergedWhatIs)
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(Strings.Health.mealPlan)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { reload(days) }
        .onChange(of: weekDay) { reload(MealPlanStore.weekDays(of: weekDay)) }
        .sheet(item: $edited) { meal in
            PlannedMealEditor(meal: meal) { saved in
                MealPlanStore.save(saved)
                reload(days)
            }
        }
    }

    /// The week's dates with arrows to the week before and after.
    private func weekBar(_ days: [String]) -> some View {
        HStack {
            Button { move(by: -7) } label: { Image(systemName: "chevron.left") }
            Spacer()
            Text("\(day(days.first).map(AppDate.numeric) ?? "") – \(day(days.last).map(AppDate.numeric) ?? "")")
                .font(.subheadline.weight(.semibold))
            Spacer()
            Button { move(by: 7) } label: { Image(systemName: "chevron.right") }
        }
        .buttonStyle(.borderless)
        .appAccentTint()
    }

    /// One day with its planned meals and an add button.
    private func daySection(_ key: String) -> some View {
        Section {
            ForEach(meals.filter { $0.dayKey == key }) { meal in
                Button { edited = meal } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(meal.title).foregroundStyle(.primary)
                        if !meal.ingredients.isEmpty {
                            Text(meal.ingredients.joined(separator: ", ")).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        }
                    }
                }
                .swipeActions {
                    Button(role: .destructive) { MealPlanStore.remove(id: meal.id); reload(MealPlanStore.weekDays(of: weekDay)) } label: {
                        Label(Strings.General.delete, systemImage: "trash")
                    }
                }
            }
            Button(Strings.Health.planAMeal, systemImage: "plus") {
                edited = PlannedMeal(dayKey: key, title: "")
            }
        } header: {
            Text(day(key).map { $0.formatted(.dateTime.weekday(.wide).day().month()) } ?? key)
        }
        .appGlassRow()
    }

    /// The date of a day key.
    private func day(_ key: String?) -> Date? {
        key.flatMap { Date(dayKey: $0) }
    }

    /// Moves to another week.
    private func move(by days: Int) {
        weekDay = Calendar.current.date(byAdding: .day, value: days, to: weekDay) ?? weekDay
        message = nil
    }

    /// Loads the week's meals.
    private func reload(_ days: [String]) {
        meals = MealPlanStore.meals(on: days)
    }

    /// Puts the week's ingredients on the shopping list in a group named after the week.
    private func addToShopping(_ days: [String]) {
        let group = Strings.Health.mealPlanFrom(day(days.first).map(AppDate.numeric) ?? "")
        let added = MealPlanShopping.addToShoppingList(meals, group: group, context: context)
        message = added == 0
            ? Strings.Health.everythingIsAlreadyOnTheShopping
            : Strings.Health.ingredientsAddedToTheShoppingList(added, group)
    }
}

/// Sets a planned meal's name and ingredients.
private struct PlannedMealEditor: View {
    @Environment(\.dismiss) private var dismiss
    let meal: PlannedMeal
    let onSave: (PlannedMeal) -> Void
    @State private var title: String
    @State private var ingredients: String

    init(meal: PlannedMeal, onSave: @escaping (PlannedMeal) -> Void) {
        self.meal = meal
        self.onSave = onSave
        _title = State(initialValue: meal.title)
        _ingredients = State(initialValue: meal.ingredients.joined(separator: "\n"))
    }

    var body: some View {
        NavigationStack {
            AppForm {
                TextField(Strings.Health.meal, text: $title)
                Section {
                    TextEditor(text: $ingredients).frame(minHeight: 140)
                } header: {
                    InfoHeader(Strings.Health.ingredients, info: Strings.Health.oneIngredientPerLineSuchAs)
                }
            }
            .navigationTitle(Strings.Health.planAMeal)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.General.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.General.save) {
                        onSave(PlannedMeal(id: meal.id, dayKey: meal.dayKey, title: title.trimmingCharacters(in: .whitespaces),
                                           ingredients: ingredients.components(separatedBy: .newlines)))
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
