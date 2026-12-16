import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI
import UIKit

/// A running training session.
struct WorkoutSessionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var store: WorkoutStore
    let plan: WorkoutPlan
    @State private var draft: WorkoutSession
    @State private var weightText: [UUID: String]
    @State private var repsText: [UUID: String]
    @State private var restEndsAt: Date?
    @State private var restTotal = 0
    @State private var restSetID: UUID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var restToken = UUID()
    @State private var showDiscard = false
    @State private var didApplyFrequent = false
    @State private var finishSummary: WorkoutFinishSummary?
    @State private var liveActivity = WorkoutActivityController()

    init(plan: WorkoutPlan) {
        self.plan = plan
        let session = WorkoutSession(plan: plan)
        _draft = State(initialValue: session)
        var weights: [UUID: String] = [:]
        var reps: [UUID: String] = [:]
        for exercise in session.exercises {
            for set in exercise.sets {
                weights[set.id] = WorkoutFormat.weight(set.weightKg)
                reps[set.id] = String(set.reps)
            }
        }
        _weightText = State(initialValue: weights)
        _repsText = State(initialValue: reps)
    }

    var body: some View {
        List {
            Section {
                Text(plan.name)
                    .font(.largeTitle.bold())
                    .listRowBackground(Color.clear)
                TimelineView(.periodic(from: draft.startedAt, by: 1)) { context in
                    let elapsed = max(0, Int(context.date.timeIntervalSince(draft.startedAt).rounded(.down)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(WorkoutFormat.duration(seconds: elapsed))
                            .font(.system(.largeTitle, design: .rounded).monospacedDigit().bold())
                        Text(Strings.Health.duration)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .listRowBackground(Color.clear)
            }
            .appGlassRow()
            if draft.exercises.isEmpty {
                ContentUnavailableView(
                    Strings.Health.noExercises,
                    systemImage: "figure.strengthtraining.traditional",
                    description: Text(Strings.Health.addExercisesToTheRoutineFirst)
                )
            }
            ForEach(Array(draft.exercises.enumerated()), id: \.element.id) { index, exercise in
                Section {
                    exerciseHeader(exercise)
                        .exerciseCardRow(.top)
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                deleteExercise(exercise.id)
                            } label: {
                                Label(Strings.Health.deleteExercise, systemImage: "trash")
                            }
                        }
                    if WorkoutProgress.readyToProgress(
                        sessions: store.sessions,
                        planID: plan.id,
                        exerciseCode: exercise.code
                    ) {
                        suggestion(index: index, exercise: exercise)
                            .exerciseCardRow(.middle)
                    } else if let next = ProgressiveOverload.suggestion(
                        sessions: store.sessions,
                        exerciseCode: exercise.code,
                        step: ProgressiveOverload.stepKg
                    ), next.changesWeight {
                        overloadRow(next, index: index)
                            .exerciseCardRow(.middle)
                    }
                    columnHeader
                        .exerciseCardRow(.middle)
                    ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { setIndex, set in
                        setRow(exerciseIndex: index, exercise: exercise, setIndex: setIndex, set: set)
                            .exerciseCardRow(setIndex == exercise.sets.count - 1 ? .bottom : .middle)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    deleteSet(exerciseID: exercise.id, setID: set.id)
                                } label: {
                                    Label(Strings.Health.deleteSet, systemImage: "trash")
                                }
                            }
                    }
                    exerciseSpacer
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .appGlassCanvas()
        .navigationTitle(Strings.Health.workout)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .background {
            WorkoutSwipeBackLock()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .onAppear {
            WorkoutRunState.isRunning = true
            UIApplication.shared.isIdleTimerDisabled = true
            ExerciseActivityImage.prepare(code: activityState.exerciseCode)
            liveActivity.start(planName: plan.name, startedAt: draft.startedAt, state: activityState)
            guard !didApplyFrequent else { return }
            didApplyFrequent = true
            applyFrequentWeights()
        }
        .onDisappear {
            WorkoutRunState.isRunning = false
            UIApplication.shared.isIdleTimerDisabled = false
            if finishSummary == nil { liveActivity.end() }
            RestTimerAlert.cancel()
        }
        .onChange(of: restEndsAt) {
            // Every path that clears the rest only sets it to nil; the notice follows here.
            if restEndsAt == nil { RestTimerAlert.cancel() }
        }
        .onChange(of: activityState) {
            ExerciseActivityImage.prepare(code: activityState.exerciseCode)
            liveActivity.update(activityState)
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button { requestClose() } label: { Image(systemName: "xmark") }
                    // Attached to the button itself, so it unfolds from the X (iOS 26) or shows as a sheet (iOS 17).
                    .confirmationDialog(
                        Strings.Health.abortWorkoutQuestion,
                        isPresented: $showDiscard,
                        titleVisibility: .visible
                    ) {
                        Button(Strings.Health.abortWorkout, role: .destructive) { dismiss() }
                        Button(Strings.Health.keepTraining, role: .cancel) {}
                    }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(Strings.General.done2) { finish() }
                    .buttonStyle(.borderedProminent)
                    .disabled(!hasCompletedSet)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(Strings.General.done2) {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
            }
        }
        .task(id: restToken) {
            await chimeWhenRestEnds()
        }
        .sheet(item: $finishSummary, onDismiss: { dismiss() }) { summary in
            WorkoutFinishSheet(summary: summary)
        }
    }

    /// An empty row that separates one exercise from the next.
    private var exerciseSpacer: some View {
        Color.clear
            .frame(height: 24)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .accessibilityHidden(true)
    }

    /// What the Live Activity shows right now.
    private var activityState: WorkoutActivityAttributes.ContentState {
        WorkoutActivityProgress.state(of: draft, restEndsAt: restEndsAt)
    }

    private var hasCompletedSet: Bool {
        draft.exercises.contains { exercise in exercise.sets.contains(where: \.completed) }
    }

    /// An exercise's header.
    private func exerciseHeader(_ exercise: WorkoutSessionExercise) -> some View {
        HStack(alignment: .center, spacing: 12) {
            ExerciseArtwork(code: exercise.code, name: exercise.name)
            VStack(alignment: .leading, spacing: 2) {
                Text(ExerciseName.formatted(exercise.name))
                    .font(.title3.weight(.semibold))
                ExerciseMetaLine(code: exercise.code, restSeconds: exercise.restSeconds)
            }
            Spacer(minLength: 8)
        }
    }

    /// The suggested weight.
    private func suggestion(index: Int, exercise: WorkoutSessionExercise) -> some View {
        let baseWeight = exercise.sets.first?.targetWeightKg ?? 0
        let baseReps = exercise.sets.first?.targetReps ?? 0
        let nextWeight = WorkoutFormat.rounded(baseWeight + 2.5)
        return VStack(alignment: .leading, spacing: 8) {
            Text(Strings.Health.youHitThePlanThreeWorkouts)
            .font(.subheadline)
            HStack(spacing: 8) {
                Button("\(WorkoutFormat.weight(nextWeight)) kg") {
                    applyWeight(nextWeight, exerciseIndex: index)
                }
                .buttonStyle(.bordered)
                Button("\(baseReps + 1) \(Strings.Health.reps2)") {
                    applyReps(baseReps + 1, exerciseIndex: index)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }

    /// The weight suggested from the last session, applied with one tap.
    private func overloadRow(_ next: ProgressiveOverload.Suggestion, index: Int) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Strings.Health.suggestion): \(WorkoutFormat.weight(next.weightKg)) kg")
                    .font(.subheadline.weight(.semibold))
                Text(Self.overloadCaption(next.reason))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Button(Strings.General.apply) {
                applyWeight(next.weightKg, exerciseIndex: index)
            }
            .buttonStyle(.bordered)
            .appAccentTint()
        }
    }

    /// Why the suggestion is what it is.
    private static func overloadCaption(_ reason: ProgressiveOverload.Reason) -> String {
        switch reason {
        case .raised: Strings.Health.youReachedEveryRepLastTime
        case .raisedTwice: Strings.Health.everyRepWith3OrMore
        case .hold: Strings.Health.holdTheWeightUntilEveryRep
        case .deload: Strings.Health.threeWorkoutsWithoutProgressALighter
        case .frequent: Strings.Health.backToUsualWeight
        }
    }

    private var columnHeader: some View {
        HStack(spacing: 8) {
            Text(Strings.Health.set).frame(width: 36, alignment: .leading)
            Text(Strings.Health.previous).frame(maxWidth: .infinity, alignment: .leading)
            Text("kg").frame(width: 64)
            Text(Strings.Health.reps).frame(width: 52)
            Image(systemName: "checkmark").frame(width: 32)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)
    }

    /// One set row.
    private func setRow(
        exerciseIndex: Int,
        exercise: WorkoutSessionExercise,
        setIndex: Int,
        set: WorkoutSessionSet
    ) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Text("\(setIndex + 1)")
                    .font(.body.weight(.semibold))
                    .frame(width: 36, height: 36)
                    .appTintedPlate(radius: 8)
                VStack(alignment: .leading, spacing: 2) {
                    if let previous = WorkoutProgress.previousPerformance(
                        sessions: store.sessions,
                        exerciseCode: exercise.code,
                        setIndex: setIndex
                    ) {
                        Text(WorkoutFormat.previous(weight: previous.weight, reps: previous.reps))
                    } else {
                        Text("–").foregroundStyle(.tertiary)
                    }
                    if let frequent = WorkoutProgress.frequentWeight(
                        sessions: store.sessions,
                        exerciseCode: exercise.code,
                        setIndex: setIndex
                    ) {
                        Text("\(Strings.Health.usual) \(WorkoutFormat.weight(frequent)) kg")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
                TextField("0", text: weightBinding(set.id))
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.plain)
                    .multilineTextAlignment(.center)
                    .font(.body.weight(.semibold))
                    .frame(width: 64, height: 36)
                    .appTintedPlate(radius: 8)
                TextField("0", text: repsBinding(set.id))
                    .keyboardType(.numberPad)
                    .textFieldStyle(.plain)
                    .multilineTextAlignment(.center)
                    .font(.body.weight(.semibold))
                    .frame(width: 52, height: 36)
                    .appTintedPlate(radius: 8)
                Button { toggle(exerciseIndex: exerciseIndex, setIndex: setIndex) } label: {
                    CheckCircleSymbol(done: set.completed)
                        .font(.title2)
                        .foregroundStyle(set.completed ? Color.green : Color.secondary)
                        .frame(width: 32, height: 36)
                }
                .buttonStyle(.borderless)
            }
            if set.completed {
                reserveRow(set.id)
            }
            if restSetID == set.id, let restEndsAt {
                RestCountdown(endsAt: restEndsAt, total: restTotal)
            } else if setIndex < exercise.sets.count - 1 {
                restDivider(exercise.restSeconds)
            }
        }
        .background(set.completed ? Color.green.opacity(0.14) : Color.clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .animation(reduceMotion ? AppMotion.reduced : AppMotion.quick, value: set.completed)
    }

    /// The rest line between sets.
    private func restDivider(_ seconds: Int) -> some View {
        HStack(spacing: 8) {
            Rectangle().fill(Color.accentColor.opacity(0.45)).frame(height: 2)
            Text(WorkoutFormat.rest(seconds))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .monospacedDigit()
            Rectangle().fill(Color.accentColor.opacity(0.45)).frame(height: 2)
        }
    }

    /// Binds a set's weight text.
    private func weightBinding(_ id: UUID) -> Binding<String> {
        Binding(get: { weightText[id] ?? "" }, set: { newValue in
            weightText[id] = newValue
            guard let weight = WorkoutFormat.weight(from: newValue) else { return }
            for exerciseIndex in draft.exercises.indices {
                guard let setIndex = draft.exercises[exerciseIndex].sets.firstIndex(where: { $0.id == id }) else { continue }
                draft.exercises[exerciseIndex].sets[setIndex].weightKg = weight
            }
        })
    }

    /// The optional reps in reserve of a completed set, which the next weight suggestion uses.
    private func reserveRow(_ id: UUID) -> some View {
        HStack {
            Text(Strings.Health.repsInReserve)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Picker(Strings.Health.repsInReserve, selection: reserveBinding(id)) {
                Text("–").tag(Int?.none)
                ForEach(0...5, id: \.self) { Text($0 == 5 ? "5+" : "\($0)").tag(Int?.some($0)) }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .appAccentTint()
        }
    }

    /// Binds a set's reps in reserve.
    private func reserveBinding(_ id: UUID) -> Binding<Int?> {
        Binding(get: {
            draft.exercises.lazy.flatMap(\.sets).first { $0.id == id }?.repsInReserve
        }, set: { value in
            for exerciseIndex in draft.exercises.indices {
                guard let setIndex = draft.exercises[exerciseIndex].sets.firstIndex(where: { $0.id == id }) else { continue }
                draft.exercises[exerciseIndex].sets[setIndex].repsInReserve = value
            }
        })
    }

    /// Binds a set's repetitions text.
    private func repsBinding(_ id: UUID) -> Binding<String> {
        Binding(get: { repsText[id] ?? "" }, set: { repsText[id] = $0.filter(\.isNumber) })
    }

    /// Prefills each set with the frequent weight, capped at what the last session used.
    private func applyFrequentWeights() {
        for exerciseIndex in draft.exercises.indices {
            let code = draft.exercises[exerciseIndex].code
            for setIndex in draft.exercises[exerciseIndex].sets.indices {
                guard let start = WorkoutProgress.startWeight(
                    sessions: store.sessions,
                    exerciseCode: code,
                    setIndex: setIndex
                ) else { continue }
                let id = draft.exercises[exerciseIndex].sets[setIndex].id
                draft.exercises[exerciseIndex].sets[setIndex].weightKg = start
                weightText[id] = WorkoutFormat.weight(start)
            }
        }
    }

    /// Deletes an exercise.
    private func deleteExercise(_ id: UUID) {
        if let exercise = draft.exercises.first(where: { $0.id == id }) {
            for set in exercise.sets {
                weightText[set.id] = nil
                repsText[set.id] = nil
                if restSetID == set.id {
                    restEndsAt = nil
                    restSetID = nil
                }
            }
        }
        draft.exercises.removeAll { $0.id == id }
    }

    /// Deletes a set.
    private func deleteSet(exerciseID: UUID, setID: UUID) {
        guard let exerciseIndex = draft.exercises.firstIndex(where: { $0.id == exerciseID }) else { return }
        draft.exercises[exerciseIndex].sets.removeAll { $0.id == setID }
        weightText[setID] = nil
        repsText[setID] = nil
        if restSetID == setID {
            restEndsAt = nil
            restSetID = nil
        }
    }

    /// Applies a weight to the following sets.
    private func applyWeight(_ weightKg: Double, exerciseIndex: Int) {
        for setIndex in draft.exercises[exerciseIndex].sets.indices {
            guard !draft.exercises[exerciseIndex].sets[setIndex].completed else { continue }
            draft.exercises[exerciseIndex].sets[setIndex].weightKg = weightKg
            weightText[draft.exercises[exerciseIndex].sets[setIndex].id] = WorkoutFormat.weight(weightKg)
        }
    }

    /// Applies repetitions to the following sets.
    private func applyReps(_ reps: Int, exerciseIndex: Int) {
        for setIndex in draft.exercises[exerciseIndex].sets.indices {
            guard !draft.exercises[exerciseIndex].sets[setIndex].completed else { continue }
            draft.exercises[exerciseIndex].sets[setIndex].reps = reps
            repsText[draft.exercises[exerciseIndex].sets[setIndex].id] = String(reps)
        }
    }

    /// Toggles a set and starts its rest.
    private func toggle(exerciseIndex: Int, setIndex: Int) {
        commitTexts()
        draft.exercises[exerciseIndex].sets[setIndex].completed.toggle()
        let set = draft.exercises[exerciseIndex].sets[setIndex]
        if set.completed {
            startRest(setID: set.id, seconds: draft.exercises[exerciseIndex].restSeconds, exercise: draft.exercises[exerciseIndex].name)
        } else if restSetID == set.id {
            restEndsAt = nil
            restSetID = nil
        }
    }

    /// Starts the rest timer and hands its end to the system, so it rings in the background too.
    ///
    /// - Parameters:
    ///   - setID: The set whose rest runs.
    ///   - seconds: The rest length; zero clears the timer.
    ///   - exercise: The exercise named in the notice.
    private func startRest(setID: UUID, seconds: Int, exercise: String) {
        guard seconds > 0 else {
            restEndsAt = nil
            restSetID = nil
            return
        }
        restTotal = seconds
        restSetID = setID
        let end = Date.now.addingTimeInterval(TimeInterval(seconds))
        restEndsAt = end
        restToken = UUID()
        RestTimerAlert.schedule(endsAt: end, exercise: exercise)
    }

    /// Plays the chime when the rest ends while the app is open.
    ///
    /// In the background the task is suspended and would ring late on return; there the
    /// notification from `RestTimerAlert` has already rung, so a late chime is skipped.
    private func chimeWhenRestEnds() async {
        guard let end = restEndsAt else { return }
        let delay = end.timeIntervalSinceNow
        if delay > 0 {
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
        }
        guard !Task.isCancelled, restEndsAt == end else { return }
        guard scenePhase == .active, RestTimerAlert.shouldChimeInApp(end: end) else { return }
        RestChime.play()
    }

    /// Stores typed values.
    private func commitTexts() {
        for exerciseIndex in draft.exercises.indices {
            for setIndex in draft.exercises[exerciseIndex].sets.indices {
                let set = draft.exercises[exerciseIndex].sets[setIndex]
                if let text = weightText[set.id], let weight = WorkoutFormat.weight(from: text) {
                    draft.exercises[exerciseIndex].sets[setIndex].weightKg = weight
                }
                if let text = repsText[set.id], let reps = Int(text) {
                    draft.exercises[exerciseIndex].sets[setIndex].reps = reps
                }
            }
        }
    }

    /// Asks before leaving a running session.
    private func requestClose() {
        commitTexts()
        showDiscard = true
    }

    /// Saves the session and updates the calendar.
    private func finish() {
        commitTexts()
        guard hasCompletedSet else { return }
        draft.finishedAt = .now
        draft.planName = plan.name
        let grade = WorkoutProgress.grade(of: draft, comparedWith: store.sessions)
        let records = WorkoutProgress.personalRecords(in: draft, sessions: store.sessions)
        let phrase = WorkoutProgress.motivation(for: grade, seed: draft.id.hashValue)
        store.save(session: draft)
        liveActivity.end()
        let finished = draft
        let sessions = store.sessions
        Task {
            await WorkoutCalendarSync.apply(session: finished, context: context, sessions: sessions)
            await AppleHealthSync.export(finished)
        }
        finishSummary = WorkoutFinishSummary(
            phrase: phrase,
            volume: WorkoutProgress.volume(of: draft),
            durationSeconds: draft.durationSeconds,
            records: records
        )
    }
}

/// The result shown after a session.
private struct WorkoutFinishSummary: Identifiable {
    let id = UUID()
    let phrase: String
    let volume: Double
    let durationSeconds: Int
    let records: [WorkoutPersonalRecord]
}

/// The sheet after a session.
private struct WorkoutFinishSheet: View {
    @Environment(\.dismiss) private var dismiss
    let summary: WorkoutFinishSummary

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(summary.phrase)
                        .font(.title.bold())
                    Text("\(Strings.Health.duration) \(WorkoutFormat.duration(seconds: summary.durationSeconds))")
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                    Text("\(Strings.Health.volume) \(WorkoutProgress.volumeText(summary.volume))")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.secondary)
                    if summary.records.isEmpty {
                        Text(Strings.Health.noNewRecord)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(summary.records) { record in
                            HStack(spacing: 8) {
                                RecordBadge()
                                Text(record.exerciseName)
                                    .lineLimit(2)
                                Spacer(minLength: 8)
                                Text("\(WorkoutFormat.weight(record.weightKg)) kg × \(record.reps)")
                                    .monospacedDigit()
                            }
                            .font(.body)
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .appGlassList()
            .navigationTitle(Strings.Health.workoutFinished)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.General.done2) { dismiss() }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// Blocks the swipe back during a session.
private struct WorkoutSwipeBackLock: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    /// Turns the back gesture off while visible.
    final class Controller: UIViewController {
        override func loadView() {
            let view = UIView()
            view.backgroundColor = .clear
            view.isUserInteractionEnabled = false
            self.view = view
        }

        override func viewDidLoad() {
            super.viewDidLoad()
            view.backgroundColor = .clear
            view.isUserInteractionEnabled = false
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            navigationController?.interactivePopGestureRecognizer?.isEnabled = false
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            navigationController?.interactivePopGestureRecognizer?.isEnabled = true
        }
    }
}

/// The running rest timer.
private struct RestCountdown: View {
    let endsAt: Date
    let total: Int

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { context in
            let remaining = max(0, endsAt.timeIntervalSince(context.date))
            let fraction = total == 0 ? 1 : min(1, max(0, 1 - remaining / Double(total)))
            let tint: Color = remaining <= 0 ? .green : .accentColor
            HStack(spacing: 12) {
                RestRing(fraction: fraction, tint: tint)
                Text(remaining <= 0 ? Strings.Health.restFinished : WorkoutFormat.rest(Int(remaining.rounded(.up))))
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(tint)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 4)
        }
    }
}

/// The progress ring of the rest timer: it fills as the rest runs out and turns green when done.
private struct RestRing: View {
    let fraction: Double
    let tint: Color

    var body: some View {
        ZStack {
            Circle().stroke(tint.opacity(0.2), lineWidth: 5)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(tint, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                // The timeline ticks four times a second; a linear step between ticks keeps the ring smooth.
                .animation(.linear(duration: 0.25), value: fraction)
        }
        .frame(width: 30, height: 30)
    }
}

/// One row of an exercise card: the exercise's rows join into one rounded, solid card.
private struct ExerciseCardRow: ViewModifier {
    var edge: ListCardEdge

    func body(content: Content) -> some View {
        content
            .listRowInsets(EdgeInsets(top: 8, leading: 30, bottom: 8, trailing: 30))
            .listRowSeparator(.hidden)
            .listRowBackground(ExerciseCardBackground(edge: edge))
    }
}

/// The background of one card row: a solid fill with an accent-tinted outline and a soft shadow.
///
/// Rows of one card are separate list rows, so the outline is open at the joints and the shadow
/// only reaches outward at the card's top and bottom, which keeps the seams invisible.
private struct ExerciseCardBackground: View {
    var edge: ListCardEdge
    @AppStyle private var style
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let light = colorScheme == .light
        let radius: CGFloat = 26
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: edge.roundsTop ? radius : 0,
            bottomLeadingRadius: edge.roundsBottom ? radius : 0,
            bottomTrailingRadius: edge.roundsBottom ? radius : 0,
            topTrailingRadius: edge.roundsTop ? radius : 0,
            style: .continuous
        )
        // The outline of a joint row is pushed outside the row, where the clip hides it.
        let overshoot: CGFloat = 4
        ZStack {
            shape.fill(style.cardFill)
                .shadow(color: .black.opacity(light ? 0.10 : 0.35), radius: 10, y: 4)
                .mask(shadowMask)
            shape.fill(LinearGradient(
                colors: [style.accent.opacity(light ? 0.07 : 0.10), .clear],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ))
            Color.clear
                .overlay {
                    shape.strokeBorder(style.accent.opacity(light ? 0.30 : 0.42), lineWidth: 1)
                        .padding(.top, edge.roundsTop ? 0 : -overshoot)
                        .padding(.bottom, edge.roundsBottom ? 0 : -overshoot)
                }
                .clipped()
        }
        .padding(.horizontal, 16)
    }

    /// Lets the shadow out to the sides and past the card's outer top and bottom, never into a joint.
    private var shadowMask: some View {
        Rectangle()
            .padding(.top, edge.roundsTop ? -30 : 0)
            .padding(.bottom, edge.roundsBottom ? -30 : 0)
            .padding(.horizontal, -30)
    }
}

private extension View {
    /// Draws this row as part of an exercise card.
    func exerciseCardRow(_ edge: ListCardEdge) -> some View {
        modifier(ExerciseCardRow(edge: edge))
    }
}
