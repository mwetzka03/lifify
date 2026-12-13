import LififyChallenges
import LififyCore
import LififyHealth
import PhotosUI
import SwiftData
import SwiftUI

/// The profile: a header with photo, name, and rank, a few figures, then personal and body data.
struct UserSettingsView: View {
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var workouts: WorkoutStore
    @AppStorage("userName") private var userName = ""
    @AppStorage(UserProfile.birthKey) private var birthRaw = ""
    @AppStorage(ProfilePhotoStore.revisionKey) private var photoRevision = 0
    @State private var heightText = UserBody.heightText()
    @State private var weightText = UserBody.weightText()
    @State private var sex = UserBody.current().sex
    @State private var goal = UserBody.current().goal
    @State private var showsCamera = false
    @State private var showsLibrary = false
    @State private var libraryItem: PhotosPickerItem?

    private var birthSelection: Binding<Date> {
        Binding(
            get: { UserProfile.birthDate() ?? UserProfile.suggestedDate() },
            set: { newValue in
                UserProfile.setBirthDate(newValue)
                birthRaw = UserProfile.birthRaw()
                BirthdayBonusService.settle(context: context)
            }
        )
    }

    var body: some View {
        let _ = photoRevision
        AppForm {
            Section {
                ProfileHeader(name: $userName, photoMenu: photoMenu)
            }
            .appGlassRow()
            Section {
                ProfileStatsGrid(sessions: workouts.sessions.count)
                BadgeLink(family: .walking)
                BadgeLink(family: .depot)
            } header: {
                Text(L("Statistik", "Statistics"))
            }
            .appGlassRow()
            InsightsSection(sessions: workouts.sessions)
            Section {
                DatePicker(L("Geburtsdatum", "Date of birth"), selection: birthSelection, in: ...Date(), displayedComponents: .date)
            } header: {
                InfoHeader(L("Persönlich", "Personal"), info: L("Dein Geburtsdatum ergibt dein Alter, und das Alter fließt in den geschätzten Tagesbedarf und damit ins Kalorienziel ein.", "Your date of birth gives your age, which goes into the estimated daily need and so into the calorie target."))
            }
            .appGlassRow()
            Section {
                MeasureField(title: L("Zentimeter", "Centimetres"), text: $heightText)
                MeasureField(title: L("Kilogramm", "Kilograms"), text: $weightText)
                Picker(L("Geschlecht", "Sex"), selection: $sex) {
                    ForEach(BodySex.allCases) { Text($0.label).tag($0) }
                }
                Picker(L("Ziel", "Goal"), selection: $goal) {
                    ForEach(BodyGoal.allCases) { Text($0.label).tag($0) }
                }
            } header: {
                InfoHeader(L("Körper", "Body"), info: L("Aus Größe, Gewicht, Alter und Geschlecht schätzt Lifify deinen Tagesbedarf an Kalorien. Das Ziel passt ihn an: „Fett verlieren“ zieht 15 % ab, „Muskeln aufbauen“ legt 10 % drauf, „Halten“ lässt ihn gleich. An Trainingstagen gibt es etwas mehr.",
                       "From height, weight, age, and sex, Lifify estimates your daily calorie need. The goal adjusts it: \"Lose fat\" takes 15 % off, \"Build muscle\" adds 10 %, \"Maintain\" leaves it. Training days get a little more."))
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(L("Profil", "Profile"))
        .navigationBarTitleDisplayMode(.inline)
        .photosPicker(isPresented: $showsLibrary, selection: $libraryItem, matching: .images)
        .onChange(of: libraryItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    ProfilePhotoStore.save(data)
                }
                libraryItem = nil
            }
        }
        .sheet(isPresented: $showsCamera) {
            CameraCapture { data in
                ProfilePhotoStore.save(data)
                showsCamera = false
            } onCancel: {
                showsCamera = false
            }
        }
        .onChange(of: heightText) { storeBody() }
        .onChange(of: weightText) { storeBody() }
        .onChange(of: sex) { storeBody() }
        .onChange(of: goal) { storeBody() }
    }

    /// The choices for the profile photo: camera, library, and removing it.
    private var photoMenu: some View {
        Group {
            if CameraCapture.isAvailable {
                Button(L("Foto aufnehmen", "Take photo"), systemImage: "camera") { showsCamera = true }
            }
            Button(L("Galerie", "Library"), systemImage: "photo") { showsLibrary = true }
            if ProfilePhotoStore.load() != nil {
                Button(role: .destructive) {
                    ProfilePhotoStore.remove()
                } label: {
                    Label(L("Bild entfernen", "Remove photo"), systemImage: "trash")
                }
            }
        }
    }

    /// Stores the body data.
    private func storeBody() {
        UserBody.save(heightText: heightText, weightText: weightText, sex: sex, goal: goal)
        NutritionLedger.settle(context: context, sessions: workouts.sessions)
    }
}

/// The top of the profile: a large photo that opens the photo menu, the name to edit in place,
/// and the rank with its level.
private struct ProfileHeader<MenuContent: View>: View {
    @Binding var name: String
    let photoMenu: MenuContent
    @Query private var challenges: [ChallengeItem]
    @Query private var completions: [ChallengeCompletion]

    var body: some View {
        let progress = LevelRules.progress(totalXP: ExperienceRules.total(challenges: challenges, completions: completions))
        VStack(spacing: 10) {
            Menu {
                photoMenu
            } label: {
                ProfileAvatar(side: 112)
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "camera.circle.fill")
                            .font(.title2)
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, Color.accentColor)
                            .appAccentTint()
                    }
            }
            TextField(L("Dein Name", "Your name"), text: $name)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            Label {
                Text("\(progress.rankLabel) · Level \(progress.level)")
            } icon: {
                Image(systemName: progress.rank.symbol).foregroundStyle(progress.rank.color)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            ProgressView(value: progress.fraction)
                .appAccentTint()
                .frame(maxWidth: 220)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

/// Figures about the person: XP, coins, longest streak, trainings, check-offs, and since when.
private struct ProfileStatsGrid: View {
    let sessions: Int
    @Environment(\.modelContext) private var context
    @Query private var challenges: [ChallengeItem]
    @Query private var completions: [ChallengeCompletion]
    @Query private var transactions: [CoinTransaction]
    @Query(sort: \Account.createdAt) private var accounts: [Account]

    var body: some View {
        let xp = ExperienceRules.total(challenges: challenges, completions: completions)
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ProfileStatTile(title: "XP", value: xp.formatted(), symbol: "sparkles")
            ProfileStatTile(title: "Coins", value: ChallengeService.walletBalance(transactions: transactions).formatted(), symbol: "c.circle.fill")
            ProfileStatTile(title: L("Längste Streak", "Longest streak"), value: WidgetPublisher.longestStreak(context: context, now: AppClock.now).formatted(), symbol: "flame.fill")
            ProfileStatTile(title: L("Trainings", "Workouts"), value: sessions.formatted(), symbol: "figure.strengthtraining.traditional")
            ProfileStatTile(title: L("Haken", "Check-offs"), value: completions.count.formatted(), symbol: "checkmark.circle.fill")
            ProfileStatTile(title: L("Dabei seit", "Member since"), value: memberSince, symbol: "calendar")
        }
        .padding(.vertical, 4)
    }

    /// The day the first account was made, which is when setup finished.
    private var memberSince: String {
        accounts.first.map { AppDate.numeric($0.createdAt) } ?? "–"
    }
}

/// One figure of the profile in a small tinted tile.
private struct ProfileStatTile: View {
    let title: String
    let value: String
    let symbol: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: symbol)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.headline)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appTintedPlate(radius: 12)
    }
}
