import LififyChallenges
import LififyCore
import LififyFinance
import LififyHealth
import SwiftData
import SwiftUI

/// The level card on top of Challenges: rank, level, and the way to the next level and rank. A tap
/// opens the rank-up page with every level and what earned XP in it; at the bottom sit this week's
/// double-XP challenges.
struct LevelCard: View {
    let progress: LevelProgress
    var challenges: [ChallengeItem] = []
    var completions: [ChallengeCompletion] = []
    /// Opens the rank-up page; without it the card does not react to taps.
    var onLevels: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let onLevels {
                Button(action: onLevels) { levelSummary(chevron: true) }
                    .buttonStyle(.plain)
            } else {
                levelSummary(chevron: false)
            }
            WeeklyBonusList(challenges: challenges, completions: completions)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appGlassCard(radius: 18)
    }

    /// Rank, level, total XP, and the bar to the next level, with a chevron when it opens the levels.
    private func levelSummary(chevron: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: progress.rank.symbol)
                    .font(.title2)
                    .foregroundStyle(progress.rank.color)
                    .frame(width: 44, height: 44)
                    .appTintedPlate(radius: 12)
                VStack(alignment: .leading, spacing: 2) {
                    Text(progress.rankLabel).font(.headline)
                    Text("Level \(progress.level) · \(progress.totalXP.formatted()) XP")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Spacer()
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            ProgressView(value: progress.fraction)
                .appAccentTint()
            HStack {
                Text("\(progress.xpIntoLevel.formatted()) / \(progress.xpForLevel.formatted()) XP")
                Spacer()
                if let next = ExperienceRank.next(after: progress.level) {
                    Text(Strings.Challenges.atLevel(next.title, next.level))
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .monospacedDigit()
        }
        .contentShape(Rectangle())
    }
}

/// The rank's own color, so Bronze looks like bronze and Ruby like a ruby.
extension ExperienceRank {
    var color: Color { Color(red: rgb.red, green: rgb.green, blue: rgb.blue) }
}

/// This week's double-XP challenges below a divider, each with a check once it is done this week.
struct WeeklyBonusList: View {
    let challenges: [ChallengeItem]
    let completions: [ChallengeCompletion]

    var body: some View {
        let picks = WeeklyBonus.picks()
        let picked = challenges.filter { picks.contains($0.id) }
        if !picked.isEmpty {
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                Label(Strings.Challenges.weeklyBonusDoubleXp, systemImage: "bolt.fill")
                    .font(.subheadline.weight(.semibold))
                    .appAccentForeground()
                ForEach(picked) { challenge in
                    HStack {
                        Image(systemName: doneThisWeek(challenge) ? "checkmark.circle.fill" : "circle")
                            .appAccentForeground()
                        Text(challenge.title).lineLimit(1)
                        Spacer()
                        Text(bonusText(challenge)).font(.caption.weight(.bold)).foregroundStyle(.secondary).monospacedDigit()
                    }
                    .font(.subheadline)
                }
            }
        }
    }

    /// The concrete XP of the next check-off, such as "+30 statt 15 XP".
    private func bonusText(_ challenge: ChallengeItem) -> String {
        let doubled = ExperienceRules.nextXP(of: challenge, completions: completions)
        let plain = max(doubled / 2, 0)
        return Strings.Challenges.insteadOfXp(doubled, plain)
    }

    /// Whether the challenge has a check this week.
    private func doneThisWeek(_ challenge: ChallengeItem) -> Bool {
        let week = WeeklyBonus.weekKey(AppClock.now)
        return completions.contains { $0.challengeID == challenge.id && WeeklyBonus.weekKey($0.date) == week }
    }
}

/// The milestones: built-in and own ladders with their next step, the abstinence steps, and hidden ones.
struct MilestoneBoard: View {
    let values: MilestoneValues
    let available: Set<MilestoneKind>
    let abstinence: [ChallengeItem]
    @State private var ladders: [MilestoneLadder] = []
    @State private var hidden: [MilestoneLadder] = []
    @State private var edited: MilestoneLadder?
    @State private var collapsed: Set<MilestoneArea> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(MilestoneArea.allCases) { area in
                let inArea = ladders.filter { $0.kind.area == area }
                let abstinent = area == .abstinence ? abstinence : []
                if !inArea.isEmpty || !abstinent.isEmpty {
                    areaBox(area, ladders: inArea, abstinence: abstinent)
                }
            }
            if !hidden.isEmpty {
                DisclosureGroup(Strings.Challenges.hidden(hidden.count)) {
                    ForEach(hidden) { ladder in
                        Button {
                            MilestoneStore.setHidden(false, for: ladder.id)
                            reload()
                        } label: {
                            Label(ladder.title, systemImage: ladder.kind.symbol)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                        .padding(.vertical, 4)
                    }
                }
                .padding(14)
                .appGlassCard(radius: 18)
            }
        }
        .sheet(item: $edited, onDismiss: reload) { MilestoneLadderForm(ladder: $0) }
        .onAppear(perform: reload)
    }

    /// One folding box of an area with its milestones; all start open.
    /// What a milestone area holds, behind the "i" of its box.
    private func areaInfo(_ area: MilestoneArea) -> String {
        let common = Strings.Challenges.milestonesAreNotCheckedOffThey
        switch area {
        case .general:
            return Strings.Challenges.checkOffsStreaksAndYourOwn + common
        case .abstinence:
            return Strings.Challenges.eachAbstinenceWithItsTimerIts + common
        case .finance:
            return Strings.Challenges.portfolioValueAndEmergencyFundThe + common
        case .health:
            return Strings.Challenges.workoutsAndStepsAlsoPerMonth + common
        }
    }

    private func areaBox(_ area: MilestoneArea, ladders: [MilestoneLadder], abstinence: [ChallengeItem]) -> some View {
        DisclosureGroup(isExpanded: Binding(
            get: { !collapsed.contains(area) },
            set: { open in if open { collapsed.remove(area) } else { collapsed.insert(area) } }
        )) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(ladders) { ladder in
                    NavigationLink {
                        MilestoneDetailView(ladder: ladder, values: values)
                    } label: {
                        ladderCard(ladder)
                    }
                    .buttonStyle(.plain)
                    .contextMenu { ladderMenu(ladder) }
                }
                ForEach(abstinence) { challenge in
                    NavigationLink {
                        AbstinenceDetailView(challengeID: challenge.id)
                    } label: {
                        abstinenceCard(challenge)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 8)
        } label: {
            HStack {
                Label("\(area.title) (\(ladders.count + abstinence.count))", systemImage: area.symbol)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Spacer()
                InfoButton(text: areaInfo(area))
            }
        }
        .padding(14)
        .appGlassCard(radius: 18)
        .appAccentTint()
    }

    /// Reads the visible and hidden ladders again.
    private func reload() {
        ladders = MilestoneStore.visible(available: available)
        hidden = MilestoneStore.all().filter { $0.hidden && (!$0.kind.isBuiltIn || available.contains($0.kind)) }
    }

    /// Edit for all; built-in ones are hidden, own ones deleted.
    @ViewBuilder
    private func ladderMenu(_ ladder: MilestoneLadder) -> some View {
        Button { edited = ladder } label: { Label(Strings.General.edit, systemImage: "pencil") }
        if ladder.kind.isBuiltIn {
            Button {
                MilestoneStore.setHidden(true, for: ladder.id)
                reload()
            } label: { Label(Strings.Challenges.hide, systemImage: "eye.slash") }
        } else {
            Button(role: .destructive) {
                MilestoneStore.remove(ladder.id)
                reload()
            } label: { Label(Strings.General.delete, systemImage: "trash") }
        }
    }

    /// One ladder: the current value, the way to the next step, and the steps as chips.
    private func ladderCard(_ ladder: MilestoneLadder) -> some View {
        let value = values.value(for: ladder)
        let reached = MilestoneStore.reached(ladder)
        let steps = ladder.steps(around: value, reached: Set(reached.keys))
        let next = steps.first { reached[$0] == nil }
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(ladder.title, systemImage: ladder.kind.symbol).font(.subheadline.weight(.semibold))
                Spacer()
                Text(ladder.difficulty.label).font(.caption).foregroundStyle(.secondary)
            }
            if let next {
                ProgressView(value: min(Double(value) / Double(max(next, 1)), 1)).appAccentTint()
                Text("\(MilestoneFormat.value(value, ladder: ladder)) / \(MilestoneFormat.value(next, ladder: ladder))")
                    .font(.caption).foregroundStyle(.secondary).monospacedDigit()
            } else {
                Text(Strings.Challenges.allStepsReached).font(.caption).foregroundStyle(.secondary)
            }
            if ladder.kind == .emergencyFund {
                EmergencyCoverageLine(fundCents: value, monthlyCostCents: values.monthlyCostCents)
            }
            let window = MilestoneWindow.indices(count: steps.count) { reached[steps[$0]] != nil }
            MilestoneStepChips(steps: steps[window].map { (MilestoneFormat.value($0, ladder: ladder), reached[$0] != nil) })
            if ladder.isRefreshing {
                Text(ladder.kind == .stepsYear
                     ? Strings.Challenges.startsAgainEachYearAFifth
                     : Strings.Challenges.startsAgainEachMonthAFifth)
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appTintedPlate(radius: 14)
    }

    /// The bonus steps of an abstinence challenge in its running streak.
    private func abstinenceCard(_ challenge: ChallengeItem) -> some View {
        let start = challenge.startDate ?? challenge.createdAt
        let reached = Set(AbstinenceRules.reached(start: start, now: AppClock.now))
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(challenge.title, systemImage: "hourglass").font(.subheadline.weight(.semibold))
                Spacer()
                Text(AbstinenceSettings.difficulty(for: challenge.id).label).font(.caption).foregroundStyle(.secondary)
            }
            let all = AbstinenceMilestone.allCases
            let window = MilestoneWindow.indices(count: all.count) { reached.contains(all[$0]) }
            MilestoneStepChips(steps: all[window].map { ($0.label, reached.contains($0)) })
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appTintedPlate(radius: 14)
    }
}

/// Milestone steps as small capsules, filled when reached.
struct MilestoneStepChips: View {
    let steps: [(String, Bool)]

    var body: some View {
        EvenBubbleRow(spacing: 6, lineSpacing: 6) {
            ForEach(Array(steps.enumerated()), id: \.offset) { _, step in
                Label(step.0, systemImage: step.1 ? "checkmark.circle.fill" : "circle")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .foregroundStyle(step.1 ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                    .background(.thinMaterial, in: Capsule())
            }
        }
        .appAccentTint()
    }
}

/// One ladder in detail: the value, the way to the next step, and every step with its reward and day.
/// An own milestone also takes its new value here.
struct MilestoneDetailView: View {
    let values: MilestoneValues
    @State private var ladder: MilestoneLadder
    @State private var editing = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var workouts: WorkoutStore

    init(ladder: MilestoneLadder, values: MilestoneValues) {
        self.values = values
        _ladder = State(initialValue: ladder)
    }

    var body: some View {
        let value = values.value(for: ladder)
        let reached = MilestoneStore.reached(ladder)
        let steps = ladder.steps(around: value, reached: Set(reached.keys))
        let next = steps.first { reached[$0] == nil }
        AppForm {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(MilestoneFormat.value(value, ladder: ladder))
                        .font(.largeTitle.bold())
                        .monospacedDigit()
                    if let next {
                        ProgressView(value: min(Double(value) / Double(max(next, 1)), 1)).appAccentTint()
                        Text(Strings.Challenges.toGoUntil(MilestoneFormat.value(max(next - value, 0), ladder: ladder), MilestoneFormat.value(next, ladder: ladder)))
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text(Strings.Challenges.allStepsReached).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
                if ladder.kind == .emergencyFund {
                    EmergencyCoverageLine(fundCents: value, monthlyCostCents: values.monthlyCostCents)
                }
                if ladder.kind == .custom {
                    Stepper(Strings.Challenges.changeValue, value: ownValue, in: 0...Int.max)
                }
            }
            Section(Strings.Challenges.steps(ladder.difficulty.label)) {
                ForEach(steps, id: \.self) { threshold in
                    let reward = MilestoneRules.reward(ladder, step: threshold)
                    let badge = MilestoneBadges.badge(kind: ladder.kind, threshold: threshold)
                    HStack {
                        if let badge {
                            BadgeMedal(symbol: badge.symbol, earned: reached[threshold] != nil)
                        } else {
                            Image(systemName: reached[threshold] != nil ? "checkmark.seal.fill" : "seal")
                                .appAccentForeground()
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            // In detail a step with a badge shows the badge's name over its value;
                            // the tiles on the board only show values.
                            Text(badge?.name ?? MilestoneFormat.value(threshold, ladder: ladder)).font(.body.weight(.semibold))
                            if badge != nil {
                                Text(MilestoneFormat.value(threshold, ladder: ladder))
                                    .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                            }
                            Text(reached[threshold].map { Strings.Challenges.reachedOn(AppDate.numeric($0)) }
                                 ?? Strings.General.openText)
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("+\(reward.xp) XP · \(reward.coins) Coins")
                            .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                    }
                }
            }
            Section {
                if ladder.kind.isBuiltIn {
                    Button(Strings.Challenges.hideMilestone) {
                        MilestoneStore.setHidden(true, for: ladder.id)
                        dismiss()
                    }
                } else {
                    Button(Strings.Challenges.deleteMilestone, role: .destructive) {
                        MilestoneStore.remove(ladder.id)
                        dismiss()
                    }
                }
            }
        }
        .navigationTitle(ladder.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button(Strings.General.edit) { editing = true } }
        .sheet(isPresented: $editing, onDismiss: reload) { MilestoneLadderForm(ladder: ladder) }
    }

    /// The own value; a change reaches its steps at once.
    private var ownValue: Binding<Int> {
        Binding(
            get: { values.value(for: ladder) },
            set: { value in
                ladder.ownValue = max(value, 0)
                ladder.ownValuePeriod = ladder.periodKey(AppClock.now)
                MilestoneStore.save(ladder)
                ProgressionService.settle(context: context, sessions: workouts.sessions)
            }
        )
    }

    /// Reads the ladder again after editing.
    private func reload() {
        ladder = MilestoneStore.all().first { $0.id == ladder.id } ?? ladder
    }
}

/// Creates or edits a milestone with the same parts as an abstinence milestone: name, difficulty,
/// and the steps; an own milestone adds its unit and value. Money is entered in euros.
struct MilestoneLadderForm: View {
    @Environment(\.dismiss) private var dismiss
    @State private var ladder: MilestoneLadder
    @State private var name: String
    @State private var unit: String
    @State private var difficulty: AbstinenceDifficulty
    @State private var focus: MilestoneFocus
    @State private var steps: [String]
    @State private var stepSizeText: String
    @State private var refreshes: Bool
    @State private var accountIDs: Set<UUID>
    @Query(sort: \Account.name) private var accounts: [Account]

    init(ladder: MilestoneLadder) {
        _refreshes = State(initialValue: ladder.isRefreshing)
        _accountIDs = State(initialValue: Set(ladder.accountIDs ?? []))
        _ladder = State(initialValue: ladder)
        _name = State(initialValue: ladder.name ?? "")
        _unit = State(initialValue: ladder.unit ?? "")
        _difficulty = State(initialValue: ladder.difficulty)
        _focus = State(initialValue: ladder.focus)
        _stepSizeText = State(initialValue: ladder.stepSize.map { ladder.kind.isMoney ? String($0 / 100) : String($0) } ?? "")
        _steps = State(initialValue: ladder.thresholds.map { ladder.kind.isMoney ? String($0 / 100) : String($0) })
    }

    var body: some View {
        NavigationStack {
            AppForm {
                Section {
                    if ladder.kind == .custom {
                        TextField(Strings.Challenges.nameEGBooksRead, text: $name)
                        TextField(Strings.Challenges.unitEGBooks, text: $unit)
                    } else {
                        LabeledContent(Strings.Challenges.measures, value: ladder.kind.title)
                    }
                    Picker(Strings.Challenges.difficulty, selection: $difficulty) {
                        ForEach(AbstinenceDifficulty.allCases) { Text($0.label).tag($0) }
                    }
                    if ladder.kind == .custom {
                        Picker(Strings.Challenges.weighting, selection: $focus) {
                            ForEach(MilestoneFocus.allCases) { Text($0.label).tag($0) }
                        }
                        Toggle(Strings.Challenges.startsAgainEachMonth, isOn: $refreshes)
                    }
                } header: {
                    InfoHeader(Strings.General.reward, info: Strings.Challenges.theDifficultyMultipliesXpAndCoins)
                }
                if ladder.kind == .emergencyFund {
                    accountSection
                }
                if ladder.stepSize != nil {
                    Section {
                        HStack {
                            TextField(Strings.Challenges.step, text: $stepSizeText).keyboardType(.numberPad)
                            if ladder.kind.isMoney { Text("€").foregroundStyle(.secondary) }
                        }
                    } header: {
                        HStack {
                            Label(Strings.Challenges.aStepEvery, systemImage: ladder.kind.symbol)
                            Spacer(minLength: 8)
                            InfoButton(text: Strings.Challenges.theStepsGoOnWithoutEnd)
                                .textCase(nil)
                        }
                    }
                } else {
                Section {
                    ForEach(steps.indices, id: \.self) { index in
                        HStack {
                            TextField(Strings.Challenges.step2, text: $steps[index]).keyboardType(.numberPad)
                            if ladder.kind.isMoney { Text("€").foregroundStyle(.secondary) }
                        }
                    }
                    .onDelete { steps.remove(atOffsets: $0) }
                    Button { steps.append("") } label: { Label(Strings.Challenges.addStep, systemImage: "plus") }
                } header: {
                    Label(Strings.Challenges.steps2, systemImage: ladder.kind.symbol)
                }
                }
            }
            .navigationTitle(ladder.kind == .custom ? ChallengeCreateMenu.ownMilestone : ladder.kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Strings.General.cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.General.save2, action: save)
                        .disabled(ladder.kind == .custom && name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    /// The accounts an emergency fund counts; with none ticked, all checking accounts count.
    private var accountSection: some View {
        Section {
            ForEach(accounts.filter { $0.kind != .portfolio && $0.kind != .savingsGroup }) { account in
                Button {
                    if accountIDs.contains(account.id) { accountIDs.remove(account.id) } else { accountIDs.insert(account.id) }
                } label: {
                    HStack {
                        Text(account.name).foregroundStyle(.primary)
                        Spacer()
                        if accountIDs.contains(account.id) || (accountIDs.isEmpty && account.kind == .checking) {
                            Image(systemName: "checkmark").appAccentForeground()
                        }
                    }
                }
            }
        } header: {
            InfoHeader(Strings.General.accounts, info: Strings.Challenges.countsTodaySBalanceWithoutA)
        }
    }

    /// Stores the ladder with its steps; reached steps stay reached.
    private func save() {
        var updated = ladder
        updated.thresholds = Array(Set(steps.compactMap { Int($0.filter(\.isNumber)) }.map { ladder.kind.isMoney ? $0 * 100 : $0 }.filter { $0 > 0 })).sorted()
        updated.difficulty = difficulty
        if ladder.kind == .custom {
            updated.focus = focus
            updated.refreshes = refreshes
        }
        if ladder.kind == .emergencyFund { updated.accountIDs = accountIDs.isEmpty ? nil : Array(accountIDs) }
        if ladder.stepSize != nil, let size = Int(stepSizeText.filter(\.isNumber)), size > 0 {
            updated.stepSize = ladder.kind.isMoney ? size * 100 : size
        }
        if ladder.kind == .custom {
            updated.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
            updated.unit = unit.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        MilestoneStore.save(updated)
        dismiss()
    }
}

/// The months of fixed and variable costs an emergency fund covers, with its traffic light.
struct EmergencyCoverageLine: View {
    let fundCents: Int
    let monthlyCostCents: Int

    var body: some View {
        if let months = EmergencyCoverage.months(fundCents: fundCents, monthlyCostCents: monthlyCostCents) {
            let marks = EmergencyCoverage.thresholds()
            let light = EmergencyCoverage.light(months: months, yellow: marks.yellow, green: marks.green)
            Label {
                Text(Strings.Challenges.coversMonthsOfFixedAndVariable(Self.format(months)))
            } icon: {
                Image(systemName: "circle.fill").foregroundStyle(Self.color(light))
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .accessibilityLabel(Strings.Challenges.emergencyFundCoversMonths(Self.format(months)))
        }
    }

    /// One decimal, in the app's language.
    private static func format(_ months: Double) -> String {
        months.formatted(.number.precision(.fractionLength(1)))
    }

    /// The traffic light's color.
    private static func color(_ light: EmergencyCoverage.Light) -> Color {
        switch light {
        case .red: .red
        case .yellow: .yellow
        case .green: .green
        }
    }
}
