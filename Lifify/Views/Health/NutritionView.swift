import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import PhotosUI
import SwiftData
import SwiftUI
import UIKit

/// The daily nutrition board.
struct NutritionBoard: View {
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var store: WorkoutStore
    @Query private var challenges: [ChallengeItem]
    @Query private var completions: [ChallengeCompletion]
    @Query private var calendarEvents: [ChallengeCalendarEvent]
    @AppStorage(UserProfile.birthKey) private var birthRaw = ""
    @AppStorage(UserBody.heightKey) private var heightRaw = 0.0
    @AppStorage(UserBody.weightKey) private var weightRaw = 0.0
    @AppStorage(UserBody.sexKey) private var sexRaw = BodySex.unspecified.rawValue
    @AppStorage(UserBody.goalKey) private var goalRaw = BodyGoal.maintain.rawValue
    @State private var day = Calendar.current.startOfDay(for: .now)
    @State private var meals: [MealRecord] = []
    @State private var edited: MealRecord?
    @State private var photoItem: PhotosPickerItem?
    @State private var showsBarcode = false
    @State private var showsPhotoPicker = false
    @State private var showsCamera = false
    @State private var showsDayPicker = false
    @State private var recognizing = false

    var body: some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let _ = birthRaw
        let key = NutritionPlan.dayKey(day, calendar: calendar)
        let dayMeals = NutritionPlan.onDay(key, meals: meals)
        let trained = NutritionPlan.trained(on: day, sessions: store.sessions, calendar: calendar)
        let measures = BodyMeasures(
            heightCm: heightRaw,
            weightKg: weightRaw,
            sex: BodySex.resolved(sexRaw),
            goal: BodyGoal.resolved(goalRaw)
        )
        let target = NutritionPlan.dayTarget(
            measures: measures,
            birth: UserProfile.birth(),
            on: day,
            trained: trained,
            calendar: calendar
        )
        VStack(alignment: .leading, spacing: 12) {
            dayBar(today: today, calendar: calendar)
            targetCard(target: target, meals: dayMeals, trained: trained, measures: measures)
            addRow
            quickAddRow(dayKey: key)
            mealCard(dayMeals)
            NavigationLink(value: HealthRoute.mealPlan) {
                Label(L("Wochenplan", "Meal plan"), systemImage: "calendar")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .appGlassCard(radius: 18)
            }
            .buttonStyle(.plain)
        }
        .onAppear(perform: reload)
        .onChange(of: day) {
            let start = min(calendar.startOfDay(for: day), today)
            if start != day { day = start }
        }
        .sheet(isPresented: $showsDayPicker) {
            NavigationStack {
                DatePicker(
                    L("Tag", "Day"),
                    selection: $day,
                    in: ...Date(),
                    displayedComponents: .date
                )
                .datePickerStyle(.graphical)
                .padding()
                .navigationTitle(L("Tag", "Day"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(L("Fertig", "Done")) { showsDayPicker = false }
                    }
                }
            }
            .presentationDetents([.medium])
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task { await attach(item, on: key) }
        }
        .sheet(isPresented: $showsCamera) {
            CameraCapture { data in
                showsCamera = false
                Task { await storePhoto(data, on: key, fromCamera: true) }
            } onCancel: {
                showsCamera = false
            }
        }
        .sheet(item: $edited) { meal in
            MealEditor(
                meal: meal,
                trained: NutritionPlan.trained(
                    on: NutritionPlan.date(from: meal.dayKey) ?? day,
                    sessions: store.sessions
                )
            ) { saved in
                MealLog.upsert(saved)
                reload()
            } onDelete: { removed in
                NutritionLedger.forget(removed, context: context)
                MealPhotoStore.remove(removed.photoName)
                MealLog.remove(id: removed.id)
                reload()
            }
        }
    }

    /// The day switcher.
    private func dayBar(today: Date, calendar: Calendar) -> some View {
        HStack {
            Button {
                shift(by: -1, calendar: calendar, today: today)
            } label: {
                Image(systemName: "chevron.left")
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
            Spacer()
            Button {
                showsDayPicker = true
            } label: {
                VStack(spacing: 2) {
                    Text(calendar.isDate(day, inSameDayAs: today) ? L("Heute", "Today") : AppDate.weekdayWide(day))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(AppDate.numeric(day))
                        .font(.headline)
                        .foregroundStyle(.primary)
                }
            }
            .buttonStyle(.plain)
            Spacer()
            Button {
                shift(by: 1, calendar: calendar, today: today)
            } label: {
                Image(systemName: "chevron.right")
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
            .disabled(calendar.isDate(day, inSameDayAs: today))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .appGlassCard(radius: 18)
    }

    /// The calorie target card.
    private func targetCard(target: Int?, meals: [MealRecord], trained: Bool, measures: BodyMeasures) -> some View {
        let eaten = NutritionPlan.rounded(.calories, meals: meals)
        let goal = BodyGoal.resolved(goalRaw)
        let sex = BodySex.resolved(sexRaw)
        return VStack(alignment: .leading, spacing: 8) {
            if let target {
                HStack(alignment: .firstTextBaseline) {
                    Text(L("Ziel", "Target"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(target) kcal")
                        .font(.title3.weight(.semibold))
                }
                HStack {
                    nutrientLine(L("Gegessen", "Eaten"), "\(eaten) kcal")
                    Spacer()
                    nutrientLine(L("Übrig", "Left"), "\(target - eaten) kcal")
                }
                nutrientBoard(meals: meals, measures: measures, sex: sex, goal: goal, calorieTarget: target)
                calorieReward(target: target, meals: meals)
                if trained {
                    Text(L(
                        "Training an diesem Tag: +\(NutritionPlan.trainingBonus) kcal.",
                        "Workout on this day: +\(NutritionPlan.trainingBonus) kcal."
                    ))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            } else if !measures.isComplete {
                Text(L(
                    "Trag Größe und Gewicht unter Nutzereinstellungen ein. Daraus wird das Tagesziel.",
                    "Add height and weight under User settings. That sets the daily target."
                ))
                .foregroundStyle(.secondary)
            }
            fastFoodCharge(meals)
            Text("\(BodyGoal.resolved(goalRaw).label) · \(BodySex.resolved(sexRaw).label)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appGlassCard(radius: 18)
    }

    /// One nutrient line.
    private func nutrientLine(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.body.weight(.semibold))
        }
    }

    /// The nutrient overview.
    private func nutrientBoard(
        meals: [MealRecord],
        measures: BodyMeasures,
        sex: BodySex,
        goal: BodyGoal,
        calorieTarget: Int
    ) -> some View {
        let headlines = NutrientGuide.headlines
        let rest = Nutrient.allCases.filter { $0 != .calories && !headlines.contains($0) }
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                ForEach(headlines) { nutrient in
                    nutrientFigure(nutrient, meals: meals, measures: measures, sex: sex, goal: goal, calorieTarget: calorieTarget, prominent: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 8) {
                ForEach(rest) { nutrient in
                    nutrientFigure(nutrient, meals: meals, measures: measures, sex: sex, goal: goal, calorieTarget: calorieTarget, prominent: false)
                }
            }
        }
    }

    /// One nutrient figure.
    private func nutrientFigure(
        _ nutrient: Nutrient,
        meals: [MealRecord],
        measures: BodyMeasures,
        sex: BodySex,
        goal: BodyGoal,
        calorieTarget: Int,
        prominent: Bool
    ) -> some View {
        let eaten = NutritionPlan.rounded(nutrient, meals: meals)
        let recommended = NutrientGuide.daily(
            nutrient,
            weightKg: measures.weightKg,
            sex: sex,
            goal: goal,
            calorieTarget: calorieTarget
        )
        let over = recommended > 0 && eaten > recommended
        return VStack(alignment: .leading, spacing: 1) {
            Text(nutrient.label)
                .font(prominent ? .caption : .caption2)
                .foregroundStyle(.secondary)
            Text("\(eaten) \(nutrient.unit)")
                .font(prominent ? .body.weight(.semibold) : .caption.weight(.semibold))
                .foregroundStyle(over ? Color.orange : Color.primary)
            Text(L("\(recommended) \(nutrient.unit) empfohlen", "\(recommended) \(nutrient.unit) suggested"))
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }

    private var addRow: some View {
        HStack(spacing: 10) {
            Menu {
                if CameraCapture.isAvailable {
                    Button(L("Foto aufnehmen", "Take photo"), systemImage: "camera") {
                        showsCamera = true
                    }
                }
                Button(L("Galerie", "Library"), systemImage: "photo.on.rectangle") {
                    showsPhotoPicker = true
                }
                Button(L("Barcode", "Barcode"), systemImage: "barcode.viewfinder") {
                    showsBarcode = true
                }
            } label: {
                Label(recognizing ? NutritionCopy.recognizing : L("Foto", "Photo"), systemImage: recognizing ? "hourglass" : "camera")
                    .frame(maxWidth: .infinity)
                    .padding(14)
                    .appGlassCard(radius: 18)
            }
            .buttonStyle(.plain)
            .disabled(recognizing)
            .photosPicker(isPresented: $showsPhotoPicker, selection: $photoItem, matching: .images)
            .sheet(isPresented: $showsBarcode) {
                BarcodeScanView(dayKey: NutritionPlan.dayKey(day)) { edited = $0 }
            }
            Button {
                let key = NutritionPlan.dayKey(day)
                edited = MealRecord(
                    dayKey: key,
                    title: "",
                    source: .manual,
                    status: .confirmed
                )
            } label: {
                Label(L("Manuell", "Manual"), systemImage: "square.and.pencil")
                    .frame(maxWidth: .infinity)
                    .padding(14)
                    .appGlassCard(radius: 18)
            }
            .buttonStyle(.plain)
        }
    }

    /// Favorites and recent meals, entered again with one tap.
    @ViewBuilder
    private func quickAddRow(dayKey: String) -> some View {
        let favorites = MealFavorites.all()
        let recent = MealFavorites.recent(in: meals)
        if !favorites.isEmpty || !recent.isEmpty {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(favorites) { quickAddChip($0, symbol: "heart.fill", dayKey: dayKey) }
                    ForEach(recent) { quickAddChip($0, symbol: "clock.arrow.circlepath", dayKey: dayKey) }
                }
            }
            .scrollIndicators(.hidden)
            .accessibilityLabel(L("Favoriten und zuletzt gegessen", "Favorites and recent meals"))
        }
    }

    /// One meal that is added to the shown day on tap.
    private func quickAddChip(_ template: MealTemplate, symbol: String, dayKey: String) -> some View {
        Button {
            MealLog.upsert(MealFavorites.meal(from: template, dayKey: dayKey))
            reload()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(template.title)
                    .lineLimit(1)
                Text("\(template.calories) kcal")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .appGlassCard(radius: 14)
        }
        .buttonStyle(.plain)
    }

    /// The day's meals.
    private func mealCard(_ dayMeals: [MealRecord]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if dayMeals.isEmpty {
                Text(NutritionCopy.emptyDay)
                    .foregroundStyle(.secondary)
                    .padding(14)
            }
            ForEach(Array(dayMeals.enumerated()), id: \.element.id) { index, meal in
                if index > 0 {
                    Divider().padding(.leading, 14)
                }
                Button {
                    edited = meal
                } label: {
                    mealRow(meal)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    favoriteButton(meal)
                    Button(role: .destructive) {
                        NutritionLedger.forget(meal, context: context)
                        MealPhotoStore.remove(meal.photoName)
                        MealLog.remove(id: meal.id)
                        reload()
                    } label: {
                        Label(L("Löschen", "Delete"), systemImage: "trash")
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appGlassCard(radius: 18)
    }

    /// Adds a meal to the favorites or removes it.
    private func favoriteButton(_ meal: MealRecord) -> some View {
        let isFavorite = MealFavorites.contains(meal)
        return Button {
            MealFavorites.toggle(meal)
            reload()
        } label: {
            Label(
                isFavorite ? L("Aus Favoriten entfernen", "Remove from favorites") : L("Zu Favoriten", "Add to favorites"),
                systemImage: isFavorite ? "heart.slash" : "heart"
            )
        }
    }

    /// One meal row.
    private func mealRow(_ meal: MealRecord) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(meal.title.isEmpty ? L("Mahlzeit", "Meal") : meal.title)
                    .foregroundStyle(.primary)
                Text(mealCaption(meal))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text("\(NutritionPlan.rounded(.calories, meals: [meal])) kcal")
                .font(.body.weight(.semibold))
            Button {
                MealFavorites.toggle(meal)
                reload()
            } label: {
                Image(systemName: MealFavorites.contains(meal) ? "heart.fill" : "heart")
                    .foregroundStyle(MealFavorites.contains(meal) ? Color.red : Color.secondary)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(L("Favorit", "Favorite"))
        }
        .padding(14)
        .contentShape(Rectangle())
    }

    /// Describes a meal.
    private func mealCaption(_ meal: MealRecord) -> String {
        let protein = NutritionPlan.rounded(.protein, meals: [meal])
        var parts = ["\(protein) \(Nutrient.protein.unit) \(Nutrient.protein.label)"]
        parts.append(meal.kind.label)
        if meal.status == .draft { parts.append(L("Entwurf", "Draft")) }
        if meal.source == .photo, !MealRecognition.isConnected {
            parts.append(NutritionCopy.recognitionPending)
        }
        return parts.joined(separator: " · ")
    }

    /// Moves the shown day.
    private func shift(by delta: Int, calendar: Calendar, today: Date) {
        guard let next = calendar.date(byAdding: .day, value: delta, to: day) else { return }
        day = min(calendar.startOfDay(for: next), today)
    }

    /// The day's calorie reward.
    private func calorieReward(target: Int?, meals: [MealRecord]) -> some View {
        let confirmed = meals.filter { $0.status == .confirmed }
        let eaten = NutritionPlan.rounded(.calories, meals: confirmed)
        let base = MealScore.coins(eaten: eaten, target: target, kinds: confirmed.map(\.kind))
        let challenge = challenges.first { $0.externalIdentifier == NutritionLedger.challengeMark }
        let streak = challenge.map {
            ChallengeService.status(for: $0, endingOn: day, completions: completions, events: calendarEvents).count
        } ?? 0
        let coins: Int
        if let challenge, base > 0 {
            coins = ChallengeService.projectedCoins(
                challenge: challenge,
                on: day,
                completions: completions,
                events: calendarEvents,
                baseCoins: base
            )
        } else {
            coins = base
        }
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(NutritionCopy.calorieChallenge)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if streak > 0 {
                    Text("\(L("Serie", "Streak")) \(streak)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if coins > 0 {
                CoinAmountView(amount: coins, showsPlus: true)
            } else {
                Text(L("0 Coins", "0 coins"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// The day's fast-food charge.
    @ViewBuilder
    private func fastFoodCharge(_ meals: [MealRecord]) -> some View {
        let count = meals.filter { $0.kind == .fastFood }.count
        if count > 0 {
            HStack {
                Text(L("Fast Food im Shop", "Fast food in the shop"))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("−\(count * MealScore.fastFoodPrice)")
                    .foregroundStyle(.red)
            }
            .font(.caption)
        }
    }

    /// Reloads the meals.
    private func reload() {
        NutritionLedger.settle(context: context, sessions: store.sessions)
        meals = MealLog.all()
    }

    /// Builds the data for the recognition.
    private func person(on key: String) -> MealPerson {
        let measures = UserBody.current()
        let calendar = Calendar.current
        let date = NutritionPlan.date(from: key, calendar: calendar) ?? day
        let age = UserProfile.birth().map { NutritionPlan.age(birth: $0, on: date, calendar: calendar) } ?? 30
        return MealPerson(
            heightCm: measures.heightCm,
            weightKg: measures.weightKg,
            age: age,
            sex: measures.sex.label,
            goal: measures.goal.label,
            trained: NutritionPlan.trained(on: date, sessions: store.sessions, calendar: calendar)
        )
    }

    /// Loads a picked photo.
    private func attach(_ item: PhotosPickerItem, on key: String) async {
        let data = try? await item.loadTransferable(type: Data.self)
        photoItem = nil
        await storePhoto(data, on: key, fromCamera: false)
    }

    /// Stores a photo and starts the recognition.
    private func storePhoto(_ data: Data?, on key: String, fromCamera: Bool) async {
        if fromCamera,
           MealCapture.keepsInLibrary(AppDefaults.store.bool(forKey: MealCapture.saveKey)),
           let data,
           let image = UIImage(data: data) {
            MealCapture.saveToLibrary(image)
        }
        let id = UUID()
        let photoName = data.flatMap { MealPhotoStore.save($0, id: id) }
        var meal = MealRecord(
            id: id,
            dayKey: key,
            title: L("Mahlzeit", "Meal"),
            note: MealRecognition.isConnected ? NutritionCopy.recognizing : NutritionCopy.recognitionPending,
            source: .photo,
            status: .draft,
            photoName: photoName
        )
        MealLog.upsert(meal)
        photoItem = nil
        reload()
        guard MealRecognition.isConnected, let data else {
            edited = meal
            return
        }
        recognizing = true
        let reading = await MealRecognition.read(image: data, person: person(on: key), correction: "")
        recognizing = false
        if let reading {
            meal.title = reading.title
            meal.kind = reading.kind
            meal.note = reading.note
            meal.nutrients = reading.nutrients
        } else {
            meal.note = NutritionCopy.recognitionFailed
        }
        MealLog.upsert(meal)
        reload()
        edited = meal
    }
}

/// Edits a meal.
private struct MealEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var meal: MealRecord
    @State private var amounts: [String: String]
    @State private var showsMore = false
    @State private var rereading = false
    let trained: Bool
    let onSave: (MealRecord) -> Void
    let onDelete: (MealRecord) -> Void

    init(meal: MealRecord, trained: Bool, onSave: @escaping (MealRecord) -> Void, onDelete: @escaping (MealRecord) -> Void) {
        _meal = State(initialValue: meal)
        var text: [String: String] = [:]
        for nutrient in Nutrient.allCases {
            let value = meal.amount(nutrient)
            text[nutrient.rawValue] = value > 0 ? MealEditor.amountText(value) : ""
        }
        _amounts = State(initialValue: text)
        self.trained = trained
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        NavigationStack {
            AppForm {
                Section {
                    TextField(L("Name", "Name"), text: $meal.title)
                    Picker(L("Art", "Kind"), selection: Binding(
                        get: { meal.kind },
                        set: { meal.kind = $0 }
                    )) {
                        ForEach(MealKind.allCases) { Text($0.label).tag($0) }
                    }
                    if meal.source == .photo {
                        Text(MealRecognition.isConnected ? meal.note : NutritionCopy.recognitionPending)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextField(
                            L("Rückmeldung an die Erkennung", "Feedback for recognition"),
                            text: $meal.correction,
                            axis: .vertical
                        )
                        .lineLimit(2...4)
                    }
                }
                .appGlassRow()
                Section {
                    ForEach(Nutrient.allCases.filter(\.isPrimary)) { nutrient in
                        amountField(nutrient)
                    }
                    MoreSettingsToggle(isExpanded: $showsMore)
                    if showsMore {
                        ForEach(Nutrient.allCases.filter { !$0.isPrimary }) { nutrient in
                            amountField(nutrient)
                        }
                    }
                }
                .appGlassRow()
                if meal.source == .photo, meal.status == .draft {
                    Section {
                        Button(rereading ? NutritionCopy.recognizing : L("Nur Rückmeldung merken", "Keep the feedback only")) {
                            Task { await keepFeedback() }
                        }
                        .disabled(rereading)
                    } header: {
                        InfoHeader(L("Rückmeldung", "Feedback"), info: MealRecognition.isConnected
                            ? L(
                                "Die Rückmeldung geht mit dem Foto noch einmal an die Erkennung. Stimmt übernimmt die Werte.",
                                "The feedback goes back to recognition with the photo. Correct keeps the values."
                            )
                            : L(
                                "Die Rückmeldung bleibt auf dem Gerät. Sie geht erst raus, wenn unter Gesundheit ein Schlüssel steht.",
                                "The feedback stays on the device. It is sent only once a key is saved under Health."
                            ))
                    }
                    .appGlassRow()
                }
            }
            .appGlassList()
            .navigationTitle(meal.source == .photo ? L("Foto prüfen", "Review photo") : L("Mahlzeit", "Meal"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Abbrechen", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .destructiveAction) {
                    if MealLog.all().contains(where: { $0.id == meal.id }) {
                        Button(L("Löschen", "Delete"), role: .destructive) {
                            onDelete(meal)
                            dismiss()
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(meal.source == .photo ? L("Stimmt", "Correct") : L("Sichern", "Save")) {
                        store(status: .confirmed)
                    }
                }
            }
        }
    }

    /// One editable nutrient.
    private func amountField(_ nutrient: Nutrient) -> some View {
        HStack {
            Text(nutrient.label)
            Spacer()
            TextField("0", text: binding(nutrient))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 90)
            Text(nutrient.unit)
                .foregroundStyle(.secondary)
                .frame(width: 36, alignment: .leading)
        }
    }

    /// Binds a nutrient's text.
    private func binding(_ nutrient: Nutrient) -> Binding<String> {
        Binding(
            get: { amounts[nutrient.rawValue] ?? "" },
            set: { amounts[nutrient.rawValue] = $0 }
        )
    }

    /// Applies the written correction through a new recognition.
    private func keepFeedback() async {
        guard MealRecognition.isConnected,
              let name = meal.photoName,
              let data = MealPhotoStore.load(name)
        else {
            store(status: .draft)
            return
        }
        rereading = true
        let measures = UserBody.current()
        let calendar = Calendar.current
        let date = NutritionPlan.date(from: meal.dayKey, calendar: calendar) ?? .now
        let person = MealPerson(
            heightCm: measures.heightCm,
            weightKg: measures.weightKg,
            age: UserProfile.birth().map { NutritionPlan.age(birth: $0, on: date, calendar: calendar) } ?? 30,
            sex: measures.sex.label,
            goal: measures.goal.label,
            trained: trained
        )
        if let reading = await MealRecognition.read(image: data, person: person, correction: meal.correction) {
            meal.title = reading.title
            meal.kind = reading.kind
            meal.note = reading.note
            for nutrient in Nutrient.allCases {
                let value = reading.nutrients[nutrient.rawValue] ?? 0
                amounts[nutrient.rawValue] = value > 0 ? MealEditor.amountText(value) : ""
            }
        } else {
            meal.note = NutritionCopy.recognitionFailed
        }
        rereading = false
        store(status: .draft)
    }

    /// Saves the meal with a status.
    private func store(status: MealStatus) {
        var saved = meal
        if saved.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            saved.title = L("Mahlzeit", "Meal")
        }
        var nutrients: [String: Double] = [:]
        for nutrient in Nutrient.allCases {
            let value = NutritionPlan.amount(from: amounts[nutrient.rawValue] ?? "")
            if value > 0 { nutrients[nutrient.rawValue] = value }
        }
        saved.nutrients = nutrients
        saved.status = status
        onSave(saved)
        dismiss()
    }

    /// Formats an amount.
    private static func amountText(_ value: Double) -> String {
        let shown = value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
        if AppDefaults.store.string(forKey: "appLanguage") == "en" { return shown }
        return shown.replacingOccurrences(of: ".", with: ",")
    }
}
