import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// The destinations inside Health.
enum HealthRoute: Hashable {
    case plan(UUID)
    case session(UUID)
    case history(UUID)
    case historyList
    case abstinence(UUID)
}

/// The Health tab.
struct HealthView: View {
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var store: WorkoutStore
    @State private var editorPlan: WorkoutPlan?
    @State private var selectedTile = 0
    @State private var historyOpen = false
    @Environment(\.colorScheme) private var scheme
    @AppStorage(AppPalette.storageKey) private var paletteRaw = AppPalette.green.rawValue

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if CardBoard.healthFiltersShareOneRow {
                    healthFilter
                }
                selectedBoard
            }
            .padding(16)
        }
        .appGlassCanvas()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: HealthRoute.self) { HealthRouteScreen(route: $0) }
        .sheet(item: $editorPlan) { plan in
            WorkoutEditorView(plan: plan)
                .environmentObject(store)
        }
        .onAppear {
            Task { await WorkoutCalendarSync.cleanup(context: context, sessions: store.sessions) }
        }
    }

    private var healthFilter: some View {
        let titles = HealthScreen.sectionTitles()
        let appearance = AppAppearance(scheme)
        let palette = AppPalette.resolved(paletteRaw)
        let accent = AppLook.accent(appearance, palette: palette).color()
        return HStack(spacing: 4) {
            ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                let selected = selectedTile == index
                Button {
                    selectedTile = index
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: CardBoard.healthSymbol(matching: title))
                        Text(title)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .foregroundStyle(selected ? accent : Color.secondary)
                    .background(selected ? accent.opacity(0.18) : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(AppLook.cardFill(appearance, palette: palette).color(), in: Capsule())
        .overlay(Capsule().strokeBorder(AppLook.cardStroke(appearance, palette: palette).color(), lineWidth: 1))
    }

    @ViewBuilder
    private var selectedBoard: some View {
        if selectedTile == 1 {
            NutritionBoard()
        } else {
            trainingBoard
        }
    }

    private var trainingBoard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                editorPlan = WorkoutPlan(name: "")
            } label: {
                Label(L("Training anlegen", "Create workout"), systemImage: "plus")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .appGlassCard(radius: 18)
            }
            .buttonStyle(.plain)
            if store.plans.isEmpty {
                Text(L("Noch kein Trainingsplan.", "No workout plan yet."))
                    .foregroundStyle(.secondary)
            }
            trainingPlans
            StepsCard()
            workoutHistory
        }
    }

    private var workoutHistory: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation { historyOpen.toggle() }
            } label: {
                HStack {
                    Label(L("Trainingsverlauf", "Workout history"), systemImage: "clock")
                    Spacer()
                    Image(systemName: historyOpen ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .appGlassCard(radius: 18)
            }
            .buttonStyle(.plain)
            if historyOpen {
                if store.sessions.isEmpty {
                    Text(L("Noch kein abgeschlossenes Training.", "No finished workout yet."))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                }
                ForEach(store.sessions) { session in
                    historyRow(session)
                }
            }
        }
    }

    /// One past session.
    private func historyRow(_ session: WorkoutSession) -> some View {
        NavigationLink(value: HealthRoute.history(session.id)) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(session.planName)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("\(AppDate.numeric(session.finishedAt)) · \(WorkoutFormat.duration(seconds: session.durationSeconds)) · \(WorkoutProgress.volumeText(WorkoutProgress.volume(of: session)))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                if !WorkoutProgress.personalRecords(in: session, sessions: store.sessions).isEmpty {
                    RecordBadge()
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .appGlassCard(radius: 18)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive) {
                store.deleteSession(id: session.id)
            } label: {
                Label(L("Löschen", "Delete"), systemImage: "trash")
            }
        }
    }

    private var trainingPlans: some View {
        let plans = store.plans
        let columns = CardBoard.challengeColumnCount
        let pairCount = plans.count - plans.count % columns
        return VStack(spacing: 10) {
            ForEach(Array(stride(from: 0, to: pairCount, by: columns)), id: \.self) { start in
                EqualHeightPair {
                    planCard(plans[start], sharesRow: true)
                    planCard(plans[start + 1], sharesRow: true)
                }
            }
            if let last = plans.last, CardBoard.spansFullWidth(index: plans.count - 1, count: plans.count) {
                planCard(last, sharesRow: false)
            }
        }
    }

    /// One plan card.
    private func planCard(_ plan: WorkoutPlan, sharesRow: Bool) -> some View {
        NavigationLink(value: HealthRoute.plan(plan.id)) {
            // No spacer here: inside an equal-height pair it would feed the measured height back and grow.
            VStack(alignment: .leading, spacing: 6) {
                Text(plan.name)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                Text(planSummary(plan))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Label(lastDoneText(plan), systemImage: "clock.arrow.circlepath")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                ExerciseIconStrip(exercises: plan.exercises)
                    .padding(.top, 2)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .modifier(PlanCardChrome(sharesRow: sharesRow))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                editorPlan = plan
            } label: {
                Label(L("Bearbeiten", "Edit"), systemImage: "pencil")
            }
            Button {
                editorPlan = store.duplicatePlan(id: plan.id)
            } label: {
                Label(L("Kopieren", "Duplicate"), systemImage: "plus.square.on.square")
            }
            Button(role: .destructive) {
                WorkoutLinkStore.removePlan(plan.id)
                store.deletePlan(id: plan.id)
            } label: {
                Label(L("Löschen", "Delete"), systemImage: "trash")
            }
        }
    }

    /// When a session of the plan last finished, or that it never ran.
    private func lastDoneText(_ plan: WorkoutPlan) -> String {
        guard let last = store.sessions.filter({ $0.planID == plan.id }).map(\.finishedAt).max() else {
            return L("Noch nicht trainiert", "Not trained yet")
        }
        return "\(L("Zuletzt", "Last")) \(AppDate.weekdayShort(last)) \(AppDate.dayMonth(last))"
    }

    /// Describes a plan.
    private func planSummary(_ plan: WorkoutPlan) -> String {
        let exercises = plan.exercises.count
        let sets = plan.exercises.reduce(0) { $0 + $1.sets.count }
        return L(
            "\(exercises) Übungen · \(sets) Sätze",
            "\(exercises) exercises · \(sets) sets"
        )
    }
}

/// Shows the screen of a route.
struct HealthRouteScreen: View {
    let route: HealthRoute

    var body: some View {
        screen
            .navigationDestination(for: HealthRoute.self) { HealthRouteScreen(route: $0) }
    }

    @ViewBuilder
    private var screen: some View {
        switch route {
        case .plan(let id):
            WorkoutPlanDetailView(planID: id)
        case .session(let id):
            WorkoutSessionRoute(planID: id)
        case .history(let id):
            WorkoutHistoryView(sessionID: id)
        case .historyList:
            WorkoutHistoryListView()
        case .abstinence(let id):
            AbstinenceDetailView(challengeID: id)
        }
    }
}

/// Opens a session for a plan.
private struct WorkoutSessionRoute: View {
    @EnvironmentObject private var store: WorkoutStore
    let planID: UUID

    var body: some View {
        if let plan = store.plan(id: planID) {
            WorkoutSessionView(plan: plan)
        } else {
            ContentUnavailableView(L("Plan nicht gefunden", "Plan not found"), systemImage: "figure.strengthtraining.traditional")
        }
    }
}

/// Details of a plan.
struct WorkoutPlanDetailView: View {
    @EnvironmentObject private var store: WorkoutStore
    let planID: UUID
    @State private var editorPlan: WorkoutPlan?
    @State private var backfilledPlan: WorkoutPlan?

    var body: some View {
        Group {
            if let plan = store.plan(id: planID) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        NavigationLink(value: HealthRoute.session(plan.id)) {
                            Text(L("Training starten", "Start workout"))
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(plan.exercises.isEmpty)
                        Button {
                            backfilledPlan = plan
                        } label: {
                            Label(L("Training nachtragen", "Add past workout"), systemImage: "clock.arrow.circlepath")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.bordered)
                        .appAccentTint()
                        .disabled(plan.exercises.isEmpty)

                        WorkoutLinkSection(planID: plan.id)

                        ForEach(plan.exercises) { exercise in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 12) {
                                    ExerciseArtwork(code: exercise.code, name: exercise.name)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(ExerciseName.formatted(exercise.name))
                                            .font(.title3.weight(.semibold))
                                        Text("\(L("Pause", "Rest")) \(WorkoutFormat.rest(exercise.restSeconds))")
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { index, set in
                                    HStack {
                                        Text("\(L("Satz", "Set")) \(index + 1)")
                                        Spacer()
                                        Text("\(WorkoutFormat.weight(set.weightKg)) kg × \(set.reps)")
                                            .monospacedDigit()
                                    }
                                    .font(.body)
                                }
                                ExerciseVolumeHistory(sessions: store.sessions, exerciseCode: exercise.code)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .appGlassCard(radius: 16)
                        }
                    }
                    .padding(12)
                }
                .appGlassCanvas()
                .navigationTitle(plan.name)
                .toolbar {
                    Button(L("Bearbeiten", "Edit")) { editorPlan = plan }
                }
                .sheet(item: $editorPlan) { plan in
                    WorkoutEditorView(plan: plan)
                        .environmentObject(store)
                }
                .sheet(item: $backfilledPlan) { plan in
                    WorkoutBackfillView(plan: plan, sessions: store.sessions)
                        .environmentObject(store)
                }
            } else {
                ContentUnavailableView(L("Plan nicht gefunden", "Plan not found"), systemImage: "figure.strengthtraining.traditional")
            }
        }
    }
}

/// The volume of an exercise in its latest sessions, as plain numbers.
private struct ExerciseVolumeHistory: View {
    let sessions: [WorkoutSession]
    let exerciseCode: String

    var body: some View {
        let points = ProgressiveOverload.volumeHistory(sessions: sessions, exerciseCode: exerciseCode)
        if !points.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text(L("Volumen", "Volume"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                ForEach(points) { point in
                    HStack {
                        Text(AppDate.numeric(point.date))
                        Spacer()
                        Text(WorkoutProgress.volumeText(point.volume))
                            .monospacedDigit()
                    }
                    .font(.caption)
                }
            }
            .padding(.top, 4)
        }
    }
}

/// Details of a past session.
struct WorkoutHistoryView: View {
    @EnvironmentObject private var store: WorkoutStore
    let sessionID: UUID

    var body: some View {
        Group {
            if let session = store.session(id: sessionID) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(AppDate.numeric(session.finishedAt))
                            .font(.headline)
                            .foregroundStyle(.secondary)
                        Text("\(L("Dauer", "Duration")) \(WorkoutFormat.duration(seconds: session.durationSeconds))")
                            .font(.title3.weight(.semibold))
                            .monospacedDigit()
                        Text("\(L("Volumen", "Volume")) \(WorkoutProgress.volumeText(WorkoutProgress.volume(of: session)))")
                            .font(.title3.weight(.semibold))
                        let performed = session.performedExercises
                        if performed.isEmpty {
                            Text(L("Keine abgeschlossene Übung.", "No completed exercise."))
                                .foregroundStyle(.secondary)
                        }
                        ForEach(performed) { exercise in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 12) {
                                    ExerciseArtwork(code: exercise.code, name: exercise.name)
                                    Text(ExerciseName.formatted(exercise.name))
                                        .font(.title3.weight(.semibold))
                                    Spacer(minLength: 8)
                                    Text(WorkoutProgress.volumeText(WorkoutProgress.volume(of: exercise)))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                }
                                ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { index, set in
                                    HStack {
                                        Text("\(index + 1)")
                                            .frame(width: 24, alignment: .leading)
                                        Text("\(WorkoutFormat.weight(set.weightKg)) kg × \(set.reps)")
                                            .monospacedDigit()
                                        Spacer()
                                        if WorkoutProgress.isPersonalRecord(
                                            set: set,
                                            exerciseCode: exercise.code,
                                            session: session,
                                            sessions: store.sessions
                                        ) {
                                            RecordBadge()
                                        }
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(Color.green)
                                    }
                                    .font(.body)
                                }
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .appGlassCard(radius: 16)
                        }
                    }
                    .padding(12)
                }
                .appGlassCanvas()
                .navigationTitle(session.planName)
            } else {
                ContentUnavailableView(L("Training nicht gefunden", "Workout not found"), systemImage: "clock")
            }
        }
    }
}

/// All past sessions.
struct WorkoutHistoryListView: View {
    @EnvironmentObject private var store: WorkoutStore

    var body: some View {
        List {
            if store.sessions.isEmpty {
                Text(L("Noch kein abgeschlossenes Training.", "No finished workout yet."))
                    .foregroundStyle(.secondary)
                    .appGlassRow()
            }
            ForEach(store.sessions) { session in
                NavigationLink(value: HealthRoute.history(session.id)) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(session.planName)
                                .font(.body.weight(.semibold))
                            Text("\(AppDate.numeric(session.finishedAt)) · \(WorkoutFormat.duration(seconds: session.durationSeconds)) · \(WorkoutProgress.volumeText(WorkoutProgress.volume(of: session)))")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        if !WorkoutProgress.personalRecords(in: session, sessions: store.sessions).isEmpty {
                            RecordBadge()
                        }
                    }
                    .padding(.vertical, 4)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        store.deleteSession(id: session.id)
                    } label: {
                        Label(L("Löschen", "Delete"), systemImage: "trash")
                    }
                }
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(L("Trainingsverlauf", "Workout history"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The exercise icons of a plan tile side by side: all of them when they fit, otherwise as many as fit plus a "+n" badge.
private struct ExerciseIconStrip: View {
    let exercises: [WorkoutPlanExercise]
    private let side: CGFloat = 28
    private let gap: CGFloat = 4

    var body: some View {
        GeometryReader { proxy in
            let split = OverlapStrip.split(total: exercises.count, width: proxy.size.width, side: side, step: side + gap)
            HStack(spacing: gap) {
                ForEach(exercises.prefix(split.shown)) { exercise in
                    ExerciseArtwork(code: exercise.code, name: exercise.name, side: side, playsVideo: false)
                }
                if split.hidden > 0 {
                    Text("+\(split.hidden)")
                        .font(.caption2.weight(.bold))
                        .frame(width: side, height: side)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: side * 0.25, style: .continuous))
                }
            }
        }
        .frame(height: side)
    }
}

/// The plan card style.
private struct PlanCardChrome: ViewModifier {
    var sharesRow: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if sharesRow {
            content.equalPairCard(radius: 18)
        } else {
            content.appGlassCard(radius: 18)
        }
    }
}

/// Marks a personal record.
struct RecordBadge: View {
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "trophy.fill")
            Text("PR")
        }
        .font(.caption.weight(.bold))
        .foregroundStyle(.orange)
    }
}
