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
                Button(L("Zutaten auf den Einkaufszettel", "Add ingredients to the shopping list"), systemImage: "cart.badge.plus") {
                    addToShopping(days)
                }
                .disabled(MealPlanShopping.ingredients(of: meals).isEmpty)
            } footer: {
                Text(message ?? L(
                    "Gleiche Zutaten werden zusammengefasst; was schon offen auf dem Zettel steht, kommt nicht doppelt dazu.",
                    "Equal ingredients are merged; what is already open on the list is not added twice."
                ))
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(L("Wochenplan", "Meal plan"))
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
                        Label(L("Löschen", "Delete"), systemImage: "trash")
                    }
                }
            }
            Button(L("Mahlzeit planen", "Plan a meal"), systemImage: "plus") {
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
        let group = L("Wochenplan ab \(day(days.first).map(AppDate.numeric) ?? "")", "Meal plan from \(day(days.first).map(AppDate.numeric) ?? "")")
        let added = MealPlanShopping.addToShoppingList(meals, group: group, context: context)
        message = added == 0
            ? L("Alles steht schon auf dem Einkaufszettel.", "Everything is already on the shopping list.")
            : L("\(added) Zutaten auf dem Einkaufszettel, Gruppe „\(group)“.", "\(added) ingredients added to the shopping list, group “\(group)”.")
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
                TextField(L("Mahlzeit", "Meal"), text: $title)
                Section {
                    TextEditor(text: $ingredients).frame(minHeight: 140)
                } header: {
                    Text(L("Zutaten", "Ingredients"))
                } footer: {
                    Text(L("Eine Zutat pro Zeile, z. B. „200 g Reis“.", "One ingredient per line, such as “200 g rice”."))
                }
            }
            .navigationTitle(L("Mahlzeit planen", "Plan a meal"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Abbrechen", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Sichern", "Save")) {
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
