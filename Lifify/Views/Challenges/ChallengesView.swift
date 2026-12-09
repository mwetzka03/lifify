import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// The challenge board with groups, pins, and history.
struct ChallengesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \ChallengeItem.createdAt, order: .reverse) private var challenges: [ChallengeItem]
    @Query(sort: \ChallengeGroup.title) private var groups: [ChallengeGroup]
    @Query(sort: \ChallengeCalendarEvent.startDate) private var calendarEvents: [ChallengeCalendarEvent]
    @Query private var completions: [ChallengeCompletion]
    @Query private var transactions: [CoinTransaction]
    /// Changes when a suggestion is dismissed, so the list refreshes.
    @State private var showsMilestones = false
    @State private var newLadder: MilestoneLadder?
    @State private var ladderRevision = 0
    @EnvironmentObject private var workouts: WorkoutStore
    @State private var model = ChallengeBoardModel()
    @State private var showingHistory = false
    @State private var createCategory: ChallengeCategory?
    @State private var showingNewGroup = false
    @State private var edited: ChallengeItem?
    @State private var editedGroup: ChallengeGroup?
    @State private var showingShop = false
    @State private var showingWallet = false
    @State private var pendingDuration: PendingDuration?
    @State private var expandedGroups: Set<UUID> = []
    @State private var groupPendingDelete: ChallengeGroup?
    @AppStorage(StreakSettings.revisionKey) private var streakRevision = 0
    @AppStorage(ChallengeCategoryStore.revisionKey) private var categoryRevision = 0
    @AppStorage(AppClock.modeKey) private var developerMode = false
    @AppStorage(AppClock.dayKey) private var developerDay = 0.0
    @AppStorage(ChallengePinStore.revisionKey) private var pinRevision = 0
    @AppStorage(ChallengeGroupPinStore.revisionKey) private var groupPinRevision = 0
    @AppStorage(WorkoutLinkStore.revisionKey) private var workoutLinkRevision = 0
    @AppStorage(AppPalette.storageKey) private var paletteRaw = AppPalette.green.rawValue
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                CapsuleSwitch(
                    items: [(L("Challenges", "Challenges"), "target"), (L("Meilensteine", "Milestones"), "flag.checkered")],
                    selection: Binding(get: { showsMilestones ? 1 : 0 }, set: { showsMilestones = $0 == 1 })
                )
                LevelCard(
                    progress: LevelRules.progress(totalXP: ExperienceRules.total(challenges: challenges, completions: completions)),
                    challenges: challenges,
                    completions: completions,
                    onHistory: { showingHistory = true }
                )
                if showsMilestones {
                    MilestoneBoard(
                        values: ProgressionService.values(context: context, sessions: workouts.sessions),
                        available: ProgressionService.availableKinds(context: context),
                        abstinence: challenges.filter { $0.category == .abstinence && !$0.isArchived }
                    )
                    .id(ladderRevision)
                } else {
                if showsPinnedBoard {
                    pinnedBoard
                }
                ForEach(activeSections) { section in
                    challengeSection(section)
                }
                if !looseGroups.isEmpty {
                    groupBoard
                }
                }
            }
            .padding(16)
        }
        .onChange(of: completions.count) {
            ProgressionService.settle(context: context, sessions: workouts.sessions)
        }
        .overlay {
            if !showsMilestones && visibleChallengesEmpty {
                ContentUnavailableView(L("Keine Challenges", "No challenges"), systemImage: "target")
            }
        }
        .toolbar {
            leadingChallengeLinks
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Menu(ChallengeCreateMenu.challenge) {
                        Button { createCategory = .sport } label: { Label(ChallengeCreateMenu.sport, systemImage: "figure.run") }
                        Button { createCategory = .other } label: { Label(ChallengeCreateMenu.other, systemImage: "target") }
                    }
                    Menu(ChallengeCreateMenu.milestone) {
                        Button { createCategory = .abstinence } label: {
                            Label(ChallengeCreateMenu.abstinence, systemImage: "hourglass")
                        }
                        Button { newLadder = MilestoneLadder(kind: .custom) } label: {
                            Label(ChallengeCreateMenu.ownMilestone, systemImage: MilestoneKind.custom.symbol)
                        }
                    }
                    Button(ChallengeCreateMenu.group) { showingNewGroup = true }
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(item: $createCategory) { category in
            ChallengeForm(challenge: nil, presetCategory: category)
        }
        .sheet(isPresented: $showingNewGroup) { ChallengeGroupForm() }
        .sheet(item: $newLadder, onDismiss: {
            ladderRevision += 1
            showsMilestones = true
        }) { MilestoneLadderForm(ladder: $0) }
        .sheet(item: $editedGroup) { ChallengeGroupForm(group: $0) }
        .sheet(item: $edited) { ChallengeForm(challenge: $0) }
        .sheet(item: $pendingDuration) { pending in
            ActualDurationSheet(suggested: pending.suggested) { minutes in
                ChallengeFinish.commit(
                    challenge: pending.challenge,
                    date: pending.date,
                    actualMinutes: minutes,
                    completions: completions,
                    transactions: transactions,
                    events: calendarEvents,
                    context: context
                )
                pendingDuration = nil
            } onCancel: {
                pendingDuration = nil
            }
        }
        .navigationDestination(isPresented: $showingShop) { ShopView() }
        .navigationDestination(isPresented: $showingWallet) { WalletView() }
        .navigationDestination(isPresented: $showingHistory) { historyScreen }
        .appGlassCanvas()
        .alert(
            L("Gruppe löschen?", "Delete the group?"),
            isPresented: Binding(
                get: { groupPendingDelete != nil },
                set: { if !$0 { groupPendingDelete = nil } }
            ),
            presenting: groupPendingDelete
        ) { group in
            Button(L("Challenges mitlöschen", "Delete challenges too"), role: .destructive) {
                removeGroup(group, challengesToo: true)
            }
            Button(L("Nur die Gruppe", "Group only")) {
                removeGroup(group, challengesToo: false)
            }
            Button(L("Abbrechen", "Cancel"), role: .cancel) {}
        } message: { group in
            Text(groupDeleteMessage(group))
        }
        .onAppear { commitSimulatedDay() }
        .onChange(of: developerDay) { commitSimulatedDay() }
        .onChange(of: developerMode) { commitSimulatedDay() }
    }

    /// Commits freezes and bonuses for the shown day.
    private func commitSimulatedDay() {
        ChallengeService.commitFreezes(for: challenges, completions: completions, events: calendarEvents, on: AppClock.now)
        AbstinenceService.settle(context: context)
    }

    @ToolbarContentBuilder
    private var leadingChallengeLinks: some ToolbarContent {
        if #available(iOS 26.0, *) {
            ToolbarItem(placement: .topBarLeading) {
                challengeLinkBubbles
            }
            .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarLeading) {
                challengeLinkBubbles
            }
        }
    }

    private var challengeLinkBubbles: some View {
        HStack(spacing: 8) {
            glassToolbarButton {
                showingShop = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "gift.fill")
                    Text(L("Shop", "Shop"))
                }
            }
            glassToolbarButton {
                showingWallet = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "c.circle.fill")
                        .foregroundStyle(.orange)
                    Text("\(ChallengeService.walletBalance(transactions: transactions))")
                        .monospacedDigit()
                        .foregroundStyle(.orange)
                }
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    /// A round toolbar button.
    @ViewBuilder
    private func glassToolbarButton<Label: View>(
        action: @escaping () -> Void,
        @ViewBuilder label: () -> Label
    ) -> some View {
        let content = label()
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .padding(.vertical, CardBoard.toolbarVerticalPadding)
            .frame(minHeight: CardBoard.toolbarMinHeight)
            .fixedSize(horizontal: true, vertical: false)
        if #available(iOS 26.0, *) {
            Button(action: action) { content }
                .buttonStyle(.glass)
        } else {
            Button(action: action) {
                content
                    .padding(.horizontal, 14)
                    .background(.regularMaterial, in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    private var visibleChallengesEmpty: Bool {
        groups.isEmpty && filteredChallenges.isEmpty
    }

    /// The completions grouped by challenge for this render.
    private var completionIndex: ChallengeCompletionIndex {
        model.index(completions: completions, hasUnsavedChanges: context.hasChanges)
    }

    private var filteredChallenges: [ChallengeItem] {
        let index = completionIndex
        return challenges.filter { challenge in
            guard !challenge.isArchived else { return false }
            guard EventChallengeLink.showsIndividual(inGroup: !challenge.groupIDs.isEmpty, singleFilter: false) else {
                return false
            }
            return ChallengeActivity.staysOnActiveList(
                recurrence: challenge.recurrence,
                hasCompletion: index.hasCompletion(challenge.id)
            )
        }
    }

    private var historySource: [ChallengeHistoryCompletion] {
        let _ = developerMode
        let _ = developerDay
        let shown = Set(ChallengePinLayout.below(ids: challenges.map(\.id), pinned: ChallengePinStore.ids()))
        let allowed = challenges.filter { shown.contains($0.id) }
        let titles = Dictionary(uniqueKeysWithValues: allowed.map { ($0.id, $0.title) })
        return completions.compactMap { completion -> ChallengeHistoryCompletion? in
            guard let title = titles[completion.challengeID] else { return nil }
            return ChallengeHistoryCompletion(challengeID: completion.challengeID, title: title, date: completion.date)
        }
    }

    private var abstinenceIDs: Set<UUID> {
        Set(challenges.filter { $0.category == .abstinence }.map(\.id))
    }

    private var abstinenceHistory: [AbstinenceHistorySpan] {
        ChallengeHistory.abstinenceSpans(historySource.filter { abstinenceIDs.contains($0.challengeID) })
    }

    private var historyDays: [ChallengeHistoryDay] {
        ChallengeHistory.grouped(completions: historySource.filter { !abstinenceIDs.contains($0.challengeID) })
    }

    private var activeSections: [ChallengeSections.Section] {
        let _ = categoryRevision
        return ChallengeSections.make(
            challenges: filteredChallenges.map { ChallengeSections.Challenge(id: $0.id, categoryRaw: $0.categoryRaw) },
            customs: ChallengeCategoryStore.all().map {
                ChallengeSections.Custom(id: $0.id, name: $0.name, separate: $0.separate)
            }
        )
    }

    /// The title of a section.
    private func sectionTitle(_ section: ChallengeSections.Section) -> String {
        switch section.id {
        case "abstinence": return L("Abstinenz", "Abstinence")
        case "sport": return L("Sport", "Sport")
        case "rest": return L("Weitere", "More")
        default:
            return ChallengeCategoryStore.all().first { $0.id.uuidString == section.id }?.name
                ?? L("Weitere", "More")
        }
    }

    private var pinnedChallenges: [ChallengeItem] {
        let _ = pinRevision
        let _ = workoutLinkRevision
        let active = challenges.filter { !$0.isArchived }
        let byID = Dictionary(uniqueKeysWithValues: active.map { ($0.id, $0) })
        return ChallengePinStore.ids().compactMap { byID[$0] }
    }

    private var pinnedGroups: [ChallengeGroup] {
        let _ = groupPinRevision
        let byID = Dictionary(uniqueKeysWithValues: groups.map { ($0.id, $0) })
        return ChallengeGroupPinStore.ids().compactMap { byID[$0] }
    }

    private var looseGroups: [ChallengeGroup] {
        let _ = groupPinRevision
        let pinned = Set(ChallengeGroupPinStore.ids())
        return groups.filter { ChallengeGroupBoard.showsInOwnSection(pinned: pinned.contains($0.id)) }
    }

    private var showsPinnedBoard: Bool {
        !pinnedChallenges.isEmpty || !pinnedGroups.isEmpty
    }

    private var pinnedBoard: some View {
        let cards = pinnedChallenges
        let pairCount = cards.count - cards.count % 2
        return VStack(alignment: .leading, spacing: 8) {
            Text(L("Angepinnt", "Pinned"))
                .appText(.section)
            if !cards.isEmpty {
                VStack(spacing: 10) {
                    ForEach(Array(stride(from: 0, to: pairCount, by: 2)), id: \.self) { start in
                        EqualHeightPair {
                            challengeCard(cards[start])
                            challengeCard(cards[start + 1])
                        }
                    }
                    if cards.count % 2 == 1, let last = cards.last {
                        challengeCard(last)
                    }
                }
            }
            if !pinnedGroups.isEmpty {
                VStack(spacing: 10) {
                    ForEach(pinnedGroups) { group in
                        groupCard(group)
                    }
                }
            }
        }
    }

    private var groupBoard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L("Gruppen", "Groups"))
                .appText(.section)
            VStack(spacing: 10) {
                ForEach(looseGroups) { group in
                    groupCard(group)
                }
            }
        }
    }

    /// The finished challenges by day and the abstinence runs, opened from the toolbar.
    private var historyScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                completedBoard
            }
            .padding(16)
        }
        .overlay {
            if historyDays.isEmpty && abstinenceHistory.isEmpty {
                ContentUnavailableView(L("Noch nichts erledigt", "Nothing done yet"), systemImage: "clock.arrow.circlepath")
            }
        }
        .appGlassCanvas()
        .navigationTitle(L("Verlauf", "History"))
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private var completedBoard: some View {
        if !abstinenceHistory.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(L("Abstinenz", "Abstinence"))
                    .appText(.section)
                ForEach(abstinenceHistory) { span in
                    abstinenceHistoryRow(span)
                }
            }
        }
        ForEach(historyDays) { day in
            VStack(alignment: .leading, spacing: 8) {
                Text(AppDate.weekdayAndNumeric(day.day))
                    .appText(.section)
                LazyVGrid(columns: CardBoard.challengeColumns(), spacing: 10) {
                    ForEach(day.entries) { entry in
                        historyRow(entry)
                    }
                }
            }
        }
    }

    /// A group with its members.
    private func groupCard(_ group: ChallengeGroup) -> some View {
        let _ = groupPinRevision
        let listed = listedGroupMembers(group)
        let open = expandedGroups.contains(group.id)
        let calendarCaption = groupCalendarCaption(group)
        return VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(group.title)
                        .font(.headline)
                    if ChallengeGroupPinStore.contains(group.id) {
                        Image(systemName: "pin.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    CoinAmountView(
                        amount: activeGroupMembers(group).reduce(0) { $0 + $1.rewardCoins }
                    )
                    Image(systemName: open ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                if let calendarCaption {
                    Text(calendarCaption)
                        .font(.caption)
                        .foregroundStyle(themeAccent)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !open {
                    ForEach(listed.prefix(3)) { challenge in
                        let done = isFinished(challenge)
                        Label(challenge.title, systemImage: done ? "checkmark" : "arrow.turn.down.right")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .opacity(done ? 0.65 : 1)
                    }
                    if listed.count > 3 {
                        Text("+\(listed.count - 3)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                if open {
                    expandedGroups.remove(group.id)
                } else {
                    expandedGroups.insert(group.id)
                }
            }
            .contextMenu {
                Button {
                    editedGroup = group
                } label: {
                    Label(L("Bearbeiten", "Edit"), systemImage: "pencil")
                }
                groupPinButton(group)
                Button(role: .destructive) {
                    if listed.isEmpty {
                        removeGroup(group, challengesToo: false)
                    } else {
                        groupPendingDelete = group
                    }
                } label: {
                    Label(L("Löschen", "Delete"), systemImage: "trash")
                }
            }
            if open {
                ForEach(listed) { challenge in
                    groupMemberCard(challenge)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appGlassCard(radius: 18)
    }

    /// One member inside a group.
    @ViewBuilder
    private func groupMemberCard(_ challenge: ChallengeItem) -> some View {
        if isFinished(challenge), challenge.recurrence == .none {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 10) {
                    AppSymbolImage(name: IconPreferenceStore.icon(for: challenge.id, fallback: "target"))
                        .frame(width: 28, height: 28)
                    Text(challenge.title)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    Spacer(minLength: 8)
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                challengeMeta(challenge)
                Text(L("Erledigt", "Done"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .equalPairCard(radius: 18)
            .opacity(0.7)
            .contextMenu {
                Button {
                    edited = challenge
                } label: {
                    Label(L("Bearbeiten", "Edit"), systemImage: "pencil")
                }
                deleteButton(challenge)
            }
        } else {
            challengeCard(challenge)
        }
    }

    /// The group's pin button.
    private func groupPinButton(_ group: ChallengeGroup) -> some View {
        let pinned = ChallengeGroupPinStore.contains(group.id)
        return Button {
            ChallengeGroupPinStore.toggle(group.id)
        } label: {
            Label(
                pinned ? L("Lösen", "Unpin") : L("Anpinnen", "Pin"),
                systemImage: pinned ? "pin.slash" : "pin"
            )
        }
    }

    /// One category section.
    private func challengeSection(_ section: ChallengeSections.Section) -> some View {
        let pinned = Set(ChallengePinStore.ids())
        let visible = Dictionary(uniqueKeysWithValues: filteredChallenges.map { ($0.id, $0) })
        let cards = section.challengeIDs.compactMap { id in
            pinned.contains(id) ? nil : visible[id]
        }
        return Group {
            if ChallengeBoard.showsCategory(unpinned: cards.count) {
                sectionStack(section, cards: cards)
            }
        }
    }

    /// The cards of a section in pairs.
    private func sectionStack(_ section: ChallengeSections.Section, cards: [ChallengeItem]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if section.showsTitle, !cards.isEmpty {
                Text(sectionTitle(section))
                    .appText(.section)
            }
            let pairCount = cards.count - cards.count % 2
            VStack(spacing: 10) {
                ForEach(Array(stride(from: 0, to: pairCount, by: 2)), id: \.self) { start in
                    EqualHeightPair {
                        challengeCard(cards[start])
                        challengeCard(cards[start + 1])
                    }
                }
                if cards.count % 2 == 1, CardBoard.singleCardUsesFullWidth, let last = cards.last {
                    challengeCard(last)
                }
                if section.id == "abstinence" {
                    createChallengeButton(.abstinence)
                }
                if section.id == "sport" {
                    createChallengeButton(.sport)
                }
            }
        }
    }

    /// The button that creates a challenge in a section.
    private func createChallengeButton(_ category: ChallengeCategory) -> some View {
        Button {
            createCategory = category
        } label: {
            Label(
                category == .abstinence ? ChallengeCreateCopy.abstinence : ChallengeCreateCopy.sport,
                systemImage: "plus"
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .appGlassCard(radius: 18)
        }
        .buttonStyle(.plain)
    }

    /// The card that fits a challenge's category.
    @ViewBuilder
    private func challengeCard(_ challenge: ChallengeItem) -> some View {
        if challenge.category == .abstinence {
            abstinenceLink(challenge)
        } else {
            regularChallengeRow(challenge)
        }
    }

    /// One abstinence run in the history.
    private func abstinenceHistoryRow(_ span: AbstinenceHistorySpan) -> some View {
        let challenge = challenges.first { $0.id == span.challengeID }
        let range = span.dayCount <= 1
            ? AppDate.numeric(span.first)
            : "\(AppDate.numeric(span.first)) – \(AppDate.numeric(span.last))"
        let days = span.dayCount == 1 ? L("1 Tag", "1 day") : "\(span.dayCount) \(L("Tage", "days"))"
        return NavigationLink {
            AbstinenceDetailView(challengeID: span.challengeID)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(span.title)
                Text("\(days) · \(range)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .appGlassCard(radius: 18)
        }
        .buttonStyle(.plain)
        .contextMenu {
            if let challenge {
                Button {
                    edited = challenge
                } label: {
                    Label(L("Bearbeiten", "Edit"), systemImage: "pencil")
                }
                deleteButton(challenge)
            }
        }
    }

    /// One finished challenge in the history, with the same lines as its tile: repetition, calendar
    /// link, and the XP, coins, and streak of that check-off.
    private func historyRow(_ entry: ChallengeHistoryEntry) -> some View {
        let challenge = challenges.first { $0.id == entry.challengeID }
        return Button {
            guard let challenge, !challenge.isReadOnly else { return }
            finish(challenge, on: entry.date)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 10) {
                    AppSymbolImage(name: IconPreferenceStore.icon(for: entry.challengeID, fallback: "target"))
                        .frame(width: 28, height: 28)
                    Text(entry.title)
                        .lineLimit(2)
                    Spacer(minLength: 8)
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(themeAccent)
                }
                if let challenge {
                    challengeMeta(
                        challenge,
                        doneNote: L("Erledigt am \(AppDate.numeric(entry.date))", "Done on \(AppDate.numeric(entry.date))"),
                        historyDate: entry.date
                    )
                } else {
                    Text(L("Erledigt am \(AppDate.numeric(entry.date))", "Done on \(AppDate.numeric(entry.date))"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .appGlassCard(radius: 18)
        }
        .buttonStyle(.plain)
        .disabled(challenge?.isReadOnly == true)
        .contextMenu {
            if let challenge {
                Button {
                    edited = challenge
                } label: {
                    Label(L("Bearbeiten", "Edit"), systemImage: "pencil")
                }
                deleteButton(challenge)
            }
        }
    }

    /// The coins a check-off paid, for the history tile.
    private func earnedCoins(_ challengeID: UUID, on date: Date) -> Int? {
        completionIndex.completions(for: challengeID).first { $0.date == date }?.earnedCoins
    }

    /// Says whether a one-time challenge is done.
    private func isFinished(_ challenge: ChallengeItem) -> Bool {
        !ChallengeActivity.staysOnActiveList(
            recurrence: challenge.recurrence,
            hasCompletion: completionIndex.hasCompletion(challenge.id)
        )
    }

    /// Lists a group's members, open ones first.
    private func listedGroupMembers(_ group: ChallengeGroup) -> [ChallengeItem] {
        challenges
            .filter { $0.belongs(to: group.id) && ChallengeGroupBoard.keepsFinishedMember(archived: $0.isArchived) }
            .sorted { lhs, rhs in
                let leftDone = isFinished(lhs)
                let rightDone = isFinished(rhs)
                if leftDone != rightDone { return !leftDone }
                return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
            }
    }

    /// Lists a group's open members.
    private func activeGroupMembers(_ group: ChallengeGroup) -> [ChallengeItem] {
        listedGroupMembers(group).filter { !isFinished($0) }
    }

    /// The card that opens an abstinence challenge.
    private func abstinenceLink(_ challenge: ChallengeItem) -> some View {
        NavigationLink {
            AbstinenceDetailView(challengeID: challenge.id)
        } label: {
            AbstinenceSummary(challenge: challenge)
                .padding(12)
                .equalPairCard(radius: 18)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                edited = challenge
            } label: {
                Label(L("Bearbeiten", "Edit"), systemImage: "pencil")
            }
            deleteButton(challenge)
            pinButton(challenge)
        }
        .overlay(alignment: .topTrailing) {
            if ChallengePinStore.contains(challenge.id) {
                Image(systemName: "pin.fill")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(8)
            }
        }
    }

    /// Checks a challenge off, asking for minutes when a slot finishes.
    private func finish(_ challenge: ChallengeItem, on date: Date) {
        if let minutes = ChallengeFinish.suggestedMinutes(
            challenge: challenge,
            on: date,
            completions: completions,
            events: calendarEvents
        ) {
            pendingDuration = PendingDuration(challenge: challenge, date: date, suggested: minutes)
            return
        }
        ChallengeFinish.commit(
            challenge: challenge,
            date: date,
            actualMinutes: nil,
            completions: completions,
            transactions: transactions,
            events: calendarEvents,
            context: context
        )
    }

    /// The pin button of a challenge.
    private func pinButton(_ challenge: ChallengeItem) -> some View {
        let pinned = ChallengePinStore.contains(challenge.id)
        let full = pinnedChallenges.count >= ChallengePinStore.limit
        return Button {
            ChallengePinStore.prune(keeping: Set(challenges.filter { !$0.isArchived }.map(\.id)))
            ChallengePinStore.toggle(challenge.id)
        } label: {
            Label(
                pinned ? L("Lösen", "Unpin") : L("Anpinnen", "Pin"),
                systemImage: pinned ? "pin.slash" : "pin"
            )
        }
        .disabled(!pinned && full)
    }

    /// The card of a regular challenge.
    private func regularChallengeRow(_ challenge: ChallengeItem) -> some View {
        let _ = pinRevision
        let _ = workoutLinkRevision
        let doneToday = ChallengeService.isCompleted(
            challenge,
            on: AppClock.now,
            completions: completionIndex.completions(for: challenge.id)
        )
        let gray = ChallengeActivity.dimsActiveRow(recurrence: challenge.recurrence, completedToday: doneToday)
        let workouts = WorkoutLinkStore.planIDs(forChallenge: challenge.id).count
        let followsNutrition = ChallengeCheckoff.isAutomatic(challenge.externalIdentifier)
        let handLocked = !ChallengeCheckoff.allowsHand(
            category: challenge.category,
            linkedWorkouts: workouts,
            followsNutrition: followsNutrition
        )
        let pinned = ChallengePinStore.contains(challenge.id)
        let note = ChallengeCheckoff.lockCaption(identifier: challenge.externalIdentifier, linkedWorkouts: workouts)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 10) {
                AppSymbolImage(name: IconPreferenceStore.icon(for: challenge.id, fallback: "target"))
                    .frame(width: 28, height: 28)
                Text(challenge.title)
                    .foregroundStyle(gray ? Color.secondary : Color.primary)
                    .lineLimit(2)
                if pinned {
                    Image(systemName: "pin.fill")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                if ChallengeBoard.showsCheckCircle(allowsHand: !handLocked) {
                    Image(systemName: doneToday ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(gray ? Color.secondary : themeAccent)
                }
            }
            challengeMeta(
                challenge,
                note: note,
                doneNote: gray ? L("Heute erledigt", "Done today") : nil
            )
        }
        .padding(12)
        .equalPairCard(radius: 18)
        .opacity(gray ? 0.55 : 1)
        .contentShape(Rectangle())
        .onTapGesture {
            guard !challenge.isReadOnly, !handLocked else { return }
            finish(challenge, on: AppClock.now)
        }
        .contextMenu {
            Button {
                edited = challenge
            } label: {
                Label(L("Bearbeiten", "Edit"), systemImage: "pencil")
            }
            deleteButton(challenge)
            pinButton(challenge)
        }
    }

    /// Deletes a challenge with its completions and links.
    /// Deletes a challenge, or for steps and nutrition points to the switch in the settings, because
    /// those challenges come and go only with their switch.
    @ViewBuilder
    private func deleteButton(_ challenge: ChallengeItem) -> some View {
        if ChallengeCheckoff.canDelete(challenge.externalIdentifier) {
            Button(role: .destructive) {
                deleteChallenge(challenge)
            } label: {
                Label(L("Löschen", "Delete"), systemImage: "trash")
            }
        } else {
            Button {} label: {
                Label(L("Ausschalten in den Einstellungen", "Turn off in Settings"), systemImage: "gearshape")
            }
            .disabled(true)
        }
    }

    private func deleteChallenge(_ challenge: ChallengeItem) {
        for completion in completions.filter({ $0.challengeID == challenge.id }) {
            transactions.filter { $0.referenceID == completion.id }.forEach(context.delete)
            context.delete(completion)
        }
        IconPreferenceStore.remove(for: challenge.id)
        ChallengePinStore.unpin(challenge.id)
        for event in calendarEvents where event.linkedChallengeID == challenge.id {
            event.linkedChallengeID = nil
        }
        ReminderLinkStore.remove(for: challenge.externalIdentifier)
        StreakSettings.remove(for: challenge.id)
        AbstinenceSettings.remove(for: challenge.id)
        ChallengeTimeStore.removeChallenge(challenge.id)
        MilestoneStore.syncChallengeLadder(challengeID: challenge.id, title: challenge.title, enabled: false)
        LinkTable.set(.challengeDifficulty, key: challenge.id.uuidString, value: nil)
        let challengeID = challenge.id.uuidString
        context.delete(challenge)
        try? context.save()
        Task { await LififyNotifications.cancel(idPrefix: challengeID) }
    }

    /// Describes a group's linked event.
    private func groupCalendarCaption(_ group: ChallengeGroup) -> String? {
        let events = calendarEvents
            .filter { !$0.isReminderSuggestion && $0.linkedChallengeGroupID == group.id }
            .sorted { $0.startDate < $1.startDate }
        return LinkCaption.calendar(
            titles: events.map(\.title),
            count: events.count,
            singleDate: events.count == 1 ? events.first?.startDate : nil
        )
    }

    /// Explains what deleting a group does.
    private func groupDeleteMessage(_ group: ChallengeGroup) -> String {
        let calendar = calendarEvents.contains { !$0.isReminderSuggestion && $0.linkedChallengeGroupID == group.id }
        if calendar {
            return L(
                "Die Verknüpfung zum Kalender wird entfernt. Sollen die Challenges in der Gruppe mit gelöscht werden? Sonst bleiben sie einzeln.",
                "The link to the calendar is removed. Should the challenges in the group be deleted too? Otherwise they stay on their own."
            )
        }
        return L(
            "Sollen die Challenges in der Gruppe mit gelöscht werden? Sonst bleiben sie einzeln.",
            "Should the challenges in the group be deleted too? Otherwise they stay on their own."
        )
    }

    /// Deletes a group, optionally with its challenges.
    private func removeGroup(_ group: ChallengeGroup, challengesToo: Bool) {
        let members = challenges.filter { $0.belongs(to: group.id) }
        let memberIDs = Set(members.map(\.id))
        for event in calendarEvents where event.linkedChallengeGroupID == group.id {
            event.linkedChallengeGroupID = nil
            if let linked = event.linkedChallengeID, memberIDs.contains(linked) {
                event.linkedChallengeID = nil
            }
            let remaining = ChallengeTimeStore.memberIDs(for: event.id).filter { !memberIDs.contains($0) }
            ChallengeTimeStore.setMembers(remaining, for: event.id)
        }
        if challengesToo {
            for member in members {
                // Steps and nutrition stay; only their switch in the settings removes them.
                if ChallengeCheckoff.canDelete(member.externalIdentifier) {
                    deleteChallenge(member)
                } else {
                    member.groupIDs = GroupRemoval.remaining(member.groupIDs, removing: group.id)
                }
            }
        } else {
            for member in members {
                member.groupIDs = GroupRemoval.remaining(member.groupIDs, removing: group.id)
            }
        }
        ChallengeGroupPinStore.unpin(group.id)
        expandedGroups.remove(group.id)
        groupPendingDelete = nil
        context.delete(group)
        try? context.save()
    }

    /// The lower part of a challenge tile: schedule, calendar link, and notes on the left, XP,
    /// coins, and streak on the right.
    ///
    /// - Parameters:
    ///   - challenge: The challenge of the tile.
    ///   - note: Why the challenge cannot be checked by hand, if so.
    ///   - doneNote: A note such as "Done today".
    ///   - historyDate: For a tile in the history, the day of the check-off; the rewards are then
    ///     what that check-off paid and the streak as it stood that day.
    private func challengeMeta(_ challenge: ChallengeItem, note: String? = nil, doneNote: String? = nil, historyDate: Date? = nil) -> some View {
        let _ = streakRevision
        let _ = developerMode
        let _ = developerDay
        let own = completionIndex.completions(for: challenge.id)
        let linked = ChallengeTimeStore.linkedEvents(for: challenge.id, in: calendarEvents).filter { event in
            !GroupCalendarLine.belongsOnGroup(eventGroupID: event.linkedChallengeGroupID, membership: challenge.groupIDs)
        }
        let minutes = ChallengeTimeStore.minutes(for: challenge.id)
        let schedule = ChallengeCardCopy.scheduleLine(recurrence: RecurrenceText.describe(challenge) ?? challenge.recurrence.label, minutes: minutes)
        let left = VStack(alignment: .leading, spacing: 2) {
            scheduleText(schedule, minutes: minutes)
            if let caption = LinkCaption.calendar(
                titles: linked.map(\.title),
                count: linked.count,
                singleDate: linked.count == 1 ? linked.first?.startDate : nil
            ) {
                Text(caption)
                    .foregroundStyle(themeAccent)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let note {
                Text(note)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let doneNote {
                Text(doneNote)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        let parts = rewardParts(challenge, own: own, historyDate: historyDate)
        // Side by side only when everything fits on one line at its natural width; otherwise the
        // rewards stack on the right and the text wraps, so nothing is cut off in a half-width tile.
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                left.fixedSize()
                Spacer(minLength: 8)
                HStack(spacing: 8) { parts }.fixedSize()
            }
            HStack(alignment: .top, spacing: 8) {
                left
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) { parts }.fixedSize()
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    /// XP, coins, and streak of a tile: what the next check-off pays, or for the history what one
    /// check-off paid and the streak on its day.
    private func rewardParts(_ challenge: ChallengeItem, own: [ChallengeCompletion], historyDate: Date?) -> ChallengeRewardParts {
        let day = historyDate ?? AppClock.now
        let streak = StreakSettings.isEnabled(for: challenge.id)
            ? ChallengeService.status(for: challenge, endingOn: day, completions: own, events: calendarEvents).count
            : nil
        let xp: Int? = challenge.category == .abstinence ? nil : historyDate.map {
            ExperienceRules.paidXP(of: challenge, on: $0, completions: own)
        } ?? ExperienceRules.nextXP(of: challenge, completions: own)
        let coins = historyDate.map { earnedCoins(challenge.id, on: $0) ?? 0 }
            ?? ChallengeService.projectedCoins(challenge: challenge, on: AppClock.now, completions: own, events: calendarEvents)
        return ChallengeRewardParts(xp: xp, coins: coins, streak: streak, accent: themeAccent)
    }

    private var themeAccent: Color {
        AppLook.accent(AppAppearance(scheme), palette: AppPalette.resolved(paletteRaw)).color()
    }

    /// The schedule line with its minutes highlighted.
    @ViewBuilder
    private func scheduleText(_ schedule: String, minutes: Int?) -> some View {
        let marker = " - "
        if (minutes ?? 0) > 0, let range = schedule.range(of: marker) {
            let head = String(schedule[..<range.lowerBound])
            let tail = String(schedule[range.lowerBound...])
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(head)
                Text(tail)
                    .foregroundStyle(themeAccent)
            }
        } else {
            Text(schedule)
        }
    }
}

/// The rewards of a challenge tile: XP first, then coins, then the streak flame.
private struct ChallengeRewardParts: View {
    let xp: Int?
    let coins: Int
    let streak: Int?
    let accent: Color

    /// How many parts are shown.
    var count: Int { 1 + (xp == nil ? 0 : 1) + (streak == nil ? 0 : 1) }

    var body: some View {
        if let xp {
            Text("+\(xp) XP")
                .font(.caption.weight(.semibold))
                .foregroundStyle(accent)
                .monospacedDigit()
        }
        CoinAmountView(amount: coins, showsPlus: true)
        if let streak {
            HStack(spacing: 2) {
                Image(systemName: "flame.fill")
                Text("\(streak)").monospacedDigit()
            }
            .foregroundStyle(.orange)
        }
    }
}

/// Creates or edits a challenge.
struct ChallengeForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \ChallengeGroup.title) private var groups: [ChallengeGroup]
    @Query(sort: \ChallengeCalendarEvent.startDate) private var formEvents: [ChallengeCalendarEvent]
    @Query(sort: \ChallengeItem.createdAt) private var formChallenges: [ChallengeItem]
    private let existing: ChallengeItem?
    @State private var sourceRecommendation: ChallengeCalendarEvent?
    @Query(sort: \ChallengeCalendarEvent.startDate) private var suggestionEvents: [ChallengeCalendarEvent]
    @State private var rejectionRevision = 0
    @State private var title: String
    @State private var details: String
    @AppStorage(ChallengeCategoryStore.revisionKey) private var categoryRevision = 0
    @State private var categoryKey: String
    @State private var showingNewCategory = false
    @State private var recurrence: ChallengeRecurrence
    @State private var startDate: Date
    @State private var hasEndDate: Bool
    @State private var endDate: Date
    @State private var weekdays: Set<Int>
    @State private var rewardCoins: Int
    @State private var streaksEnabled: Bool
    @State private var difficulty: AbstinenceDifficulty
    @State private var challengeDifficulty: ChallengeDifficulty
    @State private var createsMilestone: Bool
    @State private var durationText: String
    @State private var linkedEventID: UUID?
    @State private var groupID: UUID?
    @State private var separatedEventGroup = false
    @State private var icon: String
    @State private var syncToReminders: Bool
    @State private var offersEvents: Bool
    @State private var isSaving = false
    @State private var savedChallenge: ChallengeItem?
    @State private var saveMessage: String?

    @MainActor
    init(challenge: ChallengeItem?, recommendation: ChallengeCalendarEvent? = nil, presetCategory: ChallengeCategory? = nil) {
        let reminderMetadata = ReminderLinkStore.metadata(
            for: challenge?.externalIdentifier ?? recommendation?.externalIdentifier
        )
        existing = challenge
        _sourceRecommendation = State(initialValue: recommendation)
        _title = State(initialValue: challenge?.title ?? recommendation?.title ?? "")
        _details = State(initialValue: challenge?.details ?? recommendation?.details ?? "")
        _categoryKey = State(initialValue: ChallengeCategoryStore.selectionKey(
            for: challenge?.categoryRaw ?? presetCategory?.rawValue ?? ChallengeCategory.other.rawValue
        ))
        _recurrence = State(initialValue: challenge?.recurrence ?? reminderMetadata?.recurrence ?? .none)
        _startDate = State(initialValue: challenge?.startDate ?? recommendation?.startDate ?? .now)
        _hasEndDate = State(initialValue: challenge?.endDate != nil || reminderMetadata?.endDate != nil)
        _endDate = State(initialValue: challenge?.endDate ?? reminderMetadata?.endDate ?? Calendar.current.date(byAdding: .month, value: 1, to: .now)!)
        _weekdays = State(initialValue: challenge?.weekdaySet ?? reminderMetadata?.weekdays ?? [])
        _rewardCoins = State(initialValue: challenge?.rewardCoins ?? ChallengeDifficulty.medium.suggestedCoins)
        _challengeDifficulty = State(initialValue: challenge.map { ChallengeDifficultyStore.difficulty(for: $0.id) } ?? .medium)
        _createsMilestone = State(initialValue: challenge.map { MilestoneStore.hasChallengeLadder($0.id) } ?? true)
        _streaksEnabled = State(initialValue: challenge.map { StreakSettings.isEnabled(for: $0.id) } ?? false)
        _difficulty = State(initialValue: challenge.map { AbstinenceSettings.difficulty(for: $0.id) } ?? .medium)
        _durationText = State(initialValue: challenge.flatMap { ChallengeTimeStore.minutes(for: $0.id).map(String.init) } ?? "")
        _linkedEventID = State(initialValue: challenge.flatMap { ChallengeTimeStore.eventID(containing: $0.id) })
        _groupID = State(initialValue: challenge?.groupIDs.first)
        let presetIcon = if presetCategory == .abstinence {
            "lungs.fill"
        } else if presetCategory == .sport {
            "figure.run"
        } else {
            "target"
        }
        _icon = State(initialValue: challenge.map { IconPreferenceStore.icon(for: $0.id, fallback: presetIcon) } ?? (recommendation == nil ? presetIcon : "lightbulb"))
        _syncToReminders = State(initialValue: challenge.map { ReminderSyncPreference.isEnabled(for: $0.id) } ?? true)
        _offersEvents = State(initialValue: challenge.map { EventOffer.isEnabled(for: $0.id) } ?? true)
        _showsMoreSettings = State(initialValue: !EditorCopy.moreStartsClosed)
    }

    @State private var showsMoreSettings: Bool

    /// Suggestions from Reminders, offered while a new challenge is still empty.
    private var openRecommendations: [ChallengeCalendarEvent] {
        let _ = rejectionRevision
        return suggestionEvents.filter { $0.isReminderSuggestion && !RecommendationRejection.isRejected($0) }
    }

    /// A folded card with the suggestions; taking one fills the form, dismissing hides it for good.
    @ViewBuilder
    private var recommendationsSection: some View {
        if existing == nil, sourceRecommendation == nil, !openRecommendations.isEmpty {
            Section {
                DisclosureGroup {
                    ForEach(openRecommendations) { recommendation in
                        // Title above, buttons below on one line each, so a long title never stretches them.
                        VStack(alignment: .leading, spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(recommendation.title).font(.subheadline)
                                Text(AppDate.numeric(recommendation.startDate)).font(.caption2).foregroundStyle(.secondary)
                            }
                            HStack(spacing: 12) {
                                Button(L("Übernehmen", "Accept")) { adopt(recommendation) }
                                    .buttonStyle(.bordered)
                                    .lineLimit(1)
                                    .fixedSize()
                                Button(L("Ablehnen", "Dismiss"), role: .destructive) {
                                    RecommendationRejection.reject(recommendation)
                                    rejectionRevision += 1
                                }
                                .buttonStyle(.borderless)
                                .lineLimit(1)
                                .fixedSize()
                                Spacer(minLength: 0)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                } label: {
                    Label("\(RecommendationCopy.heading) (\(openRecommendations.count))", systemImage: "lightbulb.fill")
                }
            }
        }
    }

    /// Fills the form with a suggestion; saving then replaces the suggestion with the challenge.
    private func adopt(_ recommendation: ChallengeCalendarEvent) {
        let metadata = ReminderLinkStore.metadata(for: recommendation.externalIdentifier)
        sourceRecommendation = recommendation
        title = recommendation.title
        details = recommendation.details
        startDate = recommendation.startDate
        icon = "lightbulb"
        if let metadata {
            recurrence = metadata.recurrence
            weekdays = metadata.weekdays
            if let end = metadata.endDate {
                hasEndDate = true
                endDate = end
            }
        }
    }

    /// Difficulty and steps of an abstinence milestone, laid out like every other milestone's form.
    @ViewBuilder
    private var abstinenceMilestoneSections: some View {
        Section {
            Picker(L("Schwierigkeit", "Difficulty"), selection: $difficulty) {
                ForEach(AbstinenceDifficulty.allCases) { Text($0.label).tag($0) }
            }
        } footer: {
            Text(L(
                "Die Schwierigkeit vervielfacht XP und Coins jeder Stufe, wie unter Einstellungen › Erfolge › Meilenstein-Bonus.",
                "The difficulty multiplies XP and coins of each step, as set under Settings › Achievements › Milestone bonus."
            ))
        }
        .appGlassRow()
        Section {
            ForEach(AbstinenceMilestone.allCases) { milestone in
                HStack {
                    Text(milestone.label)
                    Spacer()
                    Text("+\(MilestoneBonus.scaled(ExperienceRules.abstinenceStepXP(milestone), difficulty)) XP · \(MilestoneBonus.abstinenceCoins(milestone, difficulty)) Coins")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
        } header: {
            Label(L("Stufen", "Steps"), systemImage: "hourglass")
        }
        .appGlassRow()
    }

    /// Difficulty, coins, the XP they bring, and the milestone switch of a recurring challenge.
    /// A new difficulty suggests its coins; the coins stay editable.
    @ViewBuilder
    private var rewardFields: some View {
        Picker(L("Schwierigkeit", "Difficulty"), selection: $challengeDifficulty) {
            ForEach(ChallengeDifficulty.allCases) { Text($0.label).tag($0) }
        }
        .onChange(of: challengeDifficulty) { _, new in rewardCoins = new.suggestedCoins }
        LabeledContent(L("Coins", "Coins")) {
            TextField("0", value: $rewardCoins, format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
        }
        let xp = ExperienceRules.xp(coins: max(rewardCoins, 0), difficulty: challengeDifficulty, index: 0, recurring: recurrence != .none)
        Text(recurrence == .none
             ? L("Bringt \(xp) XP.", "Pays \(xp) XP.")
             : L("Bringt anfangs \(xp) XP; jeder weitere Haken 2 % weniger, mindestens 30 %. Die Coins steigen mit der Streak.",
                 "Pays \(xp) XP at first; each further check-off 2 % less, at least 30 %. Coins rise with the streak."))
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    /// Whether the form edits an abstinence challenge, which has its own fields.
    private var isAbstinence: Bool { categoryKey == ChallengeCategory.abstinence.rawValue }

    /// The start time and the coins per day of an abstinence challenge.
    @ViewBuilder
    private var abstinenceEssentials: some View {
        AppDateField(title: L("Abstinent seit", "Abstinent since"), selection: $startDate, includesTime: true)
        LabeledContent(L("Coins pro Tag", "Coins per day")) {
            TextField("0", value: $rewardCoins, format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
        }
        Text(L(
            "Der Timer läuft ab diesem Zeitpunkt. Jeder Tag zahlt diese Coins; die Zeitstufen sind die Meilensteine.",
            "The timer runs from this moment. Each day pays these coins; the time steps are the milestones."
        ))
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    /// The streak switch: among the essentials for a repeating challenge, otherwise further down.
    private var streakToggle: some View {
        Toggle(L("Streaks aktivieren", "Enable streaks"), isOn: $streaksEnabled)
    }

    /// The settings most challenges never need: description, dates, category, time, group, and links.
    @ViewBuilder
    private var advancedFields: some View {
        TextField(L("Beschreibung", "Description"), text: $details, axis: .vertical)
        if !isAbstinence && recurrence != .none {
            AppDateField(title: L("Start", "Start"), selection: $startDate)
            Toggle(L("Enddatum", "End date"), isOn: $hasEndDate)
            if hasEndDate {
                AppDateField(title: L("Ende", "End"), selection: $endDate, minimum: startDate)
            }
            Toggle(L("Als Meilenstein anlegen", "Add as milestone"), isOn: $createsMilestone)
        }
        Picker(L("Kategorie", "Category"), selection: $categoryKey) {
            ForEach(ChallengeCategory.offered) { Text($0.label).tag($0.rawValue) }
            ForEach(ChallengeCategoryStore.all()) { custom in
                Text(custom.name).tag(ChallengeCategoryStore.raw(custom.id))
            }
        }
        Button(L("Kategorie anlegen", "Add category")) { showingNewCategory = true }
        if !isAbstinence && categoryKey != ChallengeCategory.sport.rawValue {
            timeFields
        }
        if !isAbstinence {
            if recurrence == .none { streakToggle }
            if existing?.isReadOnly != true, !ChallengeTimeRules.isAdopted(existing?.externalIdentifier) {
                Toggle(L("In Apple Erinnerungen sichern", "Save to Apple Reminders"), isOn: $syncToReminders)
            }
        }
        Picker(L("Gruppe", "Group"), selection: $groupID) {
            Text(L("Keine", "None")).tag(Optional<UUID>.none)
            ForEach(groups) { Text($0.title).tag(Optional($0.id)) }
        }
        if ChallengeTimeRules.allowsTime(ChallengeCategory(rawValue: categoryKey) ?? .other) {
            Toggle(L("Für Termine vorschlagen", "Suggest for events"), isOn: $offersEvents)
        }
        Text(L(
            "Dauer und Termin legen die Challenge in einen Zeit-Slot. Die Gruppe gilt zusätzlich zu der, die ein Termin anlegt. „Für Termine vorschlagen“ zeigt sie beim Zuweisen zu einem Termin.",
            "Duration and event put the challenge into a time slot. The group adds to the one an event creates. \"Suggest for events\" offers it when you assign work to an event."
        ))
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    /// The duration in minutes and the event the challenge sits in.
    @ViewBuilder
    private var timeFields: some View {
        LabeledContent(L("Dauer in Minuten", "Duration in minutes")) {
            TextField(L("Optional", "Optional"), text: $durationText)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
        }
        NavigationLink {
            ChallengeEventPicker(selection: $linkedEventID, events: linkableEvents)
        } label: {
            LabeledContent(L("Termin", "Event"), value: linkedEventTitle)
        }
    }

    var body: some View {
        NavigationStack {
            AppForm {
                recommendationsSection
                Section {
                    if existing?.isReadOnly == true {
                        Text(L("Diese Challenge stammt aus Erinnerungen.", "This challenge comes from Reminders."))
                            .foregroundStyle(.secondary)
                    }
                    TextField(L("Titel", "Title"), text: $title)
                    SymbolPicker(title: L("Symbol", "Icon"), selection: $icon)
                    let _ = categoryRevision
                    if isAbstinence {
                        abstinenceEssentials
                    } else {
                        Picker(L("Wiederholung", "Recurrence"), selection: $recurrence) {
                            ForEach(ChallengeRecurrence.allCases) { Text($0.label).tag($0) }
                        }
                        if recurrence == .weekly {
                            WeekdayPicker(selection: $weekdays)
                        }
                        rewardFields
                        if recurrence != .none { streakToggle }
                    }
                }
                .appGlassRow()
                if isAbstinence {
                    abstinenceMilestoneSections
                }
                Section {
                    MoreSettingsToggle(isExpanded: $showsMoreSettings)
                    if showsMoreSettings { advancedFields }
                }
                .appGlassRow()
                if let saveMessage {
                    Section {
                        Text(saveMessage)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                    .appGlassRow()
                }
            }
            .disabled(existing?.isReadOnly == true)
            .appGlassList()
            .navigationTitle(existing == nil ? L("Neue Challenge", "New challenge") : L("Challenge", "Challenge"))
            .onAppear(perform: separateEventGroup)
            .onChange(of: formEvents.count) { _, _ in separateEventGroup() }
            .sheet(isPresented: $showingNewCategory) {
                CustomCategoryEditor(existing: nil) { created in
                    categoryKey = ChallengeCategoryStore.raw(created.id)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("Schließen", "Close")) { dismiss() } }
                if existing?.isReadOnly != true {
                    ToolbarItem(placement: .confirmationAction) {
                        Button {
                            Task { await save() }
                        } label: {
                            if isSaving {
                                ProgressView()
                            } else {
                                Text(L("Speichern", "Save"))
                            }
                        }
                        .disabled(title.isEmpty || isSaving)
                    }
                }
            }
        }
    }

    private var linkedEventTitle: String {
        guard let linkedEventID, let event = formEvents.first(where: { $0.id == linkedEventID }) else {
            return L("Keiner", "None")
        }
        let slot = ChallengeTimeStore.plannedMinutes(for: event.id)
            ?? ChallengeTimeRules.minutes(from: event.startDate, to: event.endDate)
        let linked = ChallengeTimeStore.memberIDs(for: event.id).compactMap { ChallengeTimeStore.minutes(for: $0) }
        let when = ChallengeTimeRules.scheduleCaption(
            allDay: event.isAllDay,
            dateText: AppDate.numeric(event.startDate),
            timeText: AppDate.time(event.startDate),
            slotMinutes: slot,
            linkedMinutes: linked
        )
        return "\(event.title) · \(when)"
    }

    private var linkableEvents: [ChallengeCalendarEvent] {
        formEvents.filter { event in
            guard !event.isReminderSuggestion else { return false }
            let selected = event.id == linkedEventID
            if !selected, event.isAllDay { return false }
            let linked = event.linkedChallengeID.flatMap { id in formChallenges.first { $0.id == id } }
            var minutes = ChallengeTimeStore.memberIDs(for: event.id).compactMap { ChallengeTimeStore.minutes(for: $0) }
            if let linked,
               let extra = ChallengeTimeStore.minutes(for: linked.id),
               !ChallengeTimeRules.isExclusiveLink(category: linked.category, identifier: linked.externalIdentifier),
               event.linkedChallengeID.map({ !ChallengeTimeStore.memberIDs(for: event.id).contains($0) }) == true {
                minutes.append(extra)
            }
            let slot = ChallengeTimeStore.plannedMinutes(for: event.id)
                ?? ChallengeTimeRules.minutes(from: event.startDate, to: event.endDate)
            var otherIDs = ChallengeTimeStore.memberIDs(for: event.id).filter { $0 != existing?.id }
            if let linkedID = event.linkedChallengeID, linkedID != existing?.id, !otherIDs.contains(linkedID) {
                otherIDs.append(linkedID)
            }
            let others = otherIDs.compactMap { id in formChallenges.first { $0.id == id }?.recurrence }
            if !selected, !EventRewrite.canShare(adding: recurrence, others: others) { return false }
            return ChallengeTimeRules.canOffer(
                exclusive: ChallengeTimeRules.isExclusiveLink(
                    category: linked?.category,
                    identifier: linked?.externalIdentifier
                ),
                slotMinutes: slot,
                linkedMinutes: minutes,
                keepingSelection: selected
            )
        }
        .sorted { $0.startDate < $1.startDate }
    }

    /// Leaves the group that came from an event.
    private func separateEventGroup() {
        guard !separatedEventGroup, let existing else { return }
        guard let eventID = linkedEventID else {
            separatedEventGroup = true
            return
        }
        guard let event = formEvents.first(where: { $0.id == eventID }) else { return }
        separatedEventGroup = true
        groupID = existing.groupIDs.first { $0 != event.linkedChallengeGroupID }
    }

    /// Places the challenge on the chosen event.
    private func assignEvent(_ challenge: ChallengeItem) {
        if let eventID = linkedEventID, let event = formEvents.first(where: { $0.id == eventID }) {
            let existingMembers = ChallengeTimeStore.memberIDs(for: eventID).filter { $0 != challenge.id }
            var otherIDs = existingMembers
            if let linked = event.linkedChallengeID, linked != challenge.id, !otherIDs.contains(linked) {
                otherIDs.append(linked)
            }
            let others = otherIDs.compactMap { id in formChallenges.first { $0.id == id }?.recurrence }
            var eventGroup: UUID?
            if EventRewrite.canShare(adding: challenge.recurrence, others: others) {
                eventGroup = event.linkedChallengeGroupID
                var members = existingMembers
                members.append(challenge.id)
                ChallengeTimeStore.setMembers(members, for: eventID)
                if EventRewrite.acceptsSharedEvent(challenge.recurrence) {
                    let ids = EventChallengeLink.members(already: members, linked: event.linkedChallengeID, adding: challenge.id)
                    let shareable = ids.filter { id in
                        id == challenge.id || formChallenges.first { $0.id == id }?.recurrence == .none
                    }
                    if let joined = EventGroupSync.join(event: event, challengeIDs: shareable, context: context) {
                        event.linkedChallengeGroupID = joined
                        eventGroup = joined
                    }
                }
                EventGroupSync.place(challenge, on: event)
                if let placed = challenge.startDate { startDate = placed }
                weekdays = challenge.weekdaySet
                if let end = challenge.endDate {
                    endDate = end
                    hasEndDate = true
                } else if recurrence != .none {
                    hasEndDate = false
                }
            }
            challenge.groupIDs = ChallengeGroups.membership(chosen: groupID, eventGroup: eventGroup)
        } else if let current = ChallengeTimeStore.eventID(containing: challenge.id) {
            var members = ChallengeTimeStore.memberIDs(for: current)
            members.removeAll { $0 == challenge.id }
            ChallengeTimeStore.setMembers(members, for: current)
            challenge.groupIDs = ChallengeGroups.membership(chosen: groupID, eventGroup: nil)
        } else {
            challenge.groupIDs = ChallengeGroups.membership(chosen: groupID, eventGroup: nil)
        }
    }

    /// Validates and saves the challenge.
    @MainActor
    private func save() async {
        guard !title.isEmpty else { return }
        isSaving = true
        saveMessage = nil
        defer { isSaving = false }

        let challenge = existing ?? savedChallenge ?? ChallengeItem(
            title: title,
            externalIdentifier: sourceRecommendation?.externalIdentifier
        )
        challenge.title = title
        challenge.details = details
        let abstinence = categoryKey == ChallengeCategory.abstinence.rawValue
        challenge.categoryRaw = categoryKey
        challenge.recurrence = abstinence ? .daily : recurrence
        challenge.startDate = startDate
        challenge.endDate = abstinence ? nil : (recurrence != .none && hasEndDate ? endDate : nil)
        challenge.weekdaySet = !abstinence && recurrence == .weekly ? weekdays : []
        challenge.rewardCoins = max(rewardCoins, 0)
        challenge.streakTarget = 0
        if abstinence {
            StreakSettings.setEnabled(false, for: challenge.id)
            AbstinenceSettings.setDifficulty(difficulty, for: challenge.id)
        } else {
            StreakSettings.setEnabled(streaksEnabled, for: challenge.id)
            AbstinenceSettings.remove(for: challenge.id)
            ChallengeDifficultyStore.set(challengeDifficulty, for: challenge.id)
            let challengeID = challenge.id.uuidString
            Task { await LififyNotifications.cancel(idPrefix: challengeID) }
        }
        if existing == nil, savedChallenge == nil {
            context.insert(challenge)
            savedChallenge = challenge
        }
        if let sourceRecommendation, sourceRecommendation.modelContext != nil {
            context.delete(sourceRecommendation)
        }
        if !abstinence && categoryKey != ChallengeCategory.sport.rawValue {
            let minutes = Int(durationText.trimmingCharacters(in: .whitespaces))
            ChallengeTimeStore.setMinutes(minutes, for: challenge.id)
            assignEvent(challenge)
        } else {
            ChallengeTimeStore.removeChallenge(challenge.id)
            challenge.groupIDs = ChallengeGroups.membership(chosen: groupID, eventGroup: nil)
        }
        if abstinence { syncToReminders = false }
        IconPreferenceStore.set(icon, for: challenge.id)
        MilestoneStore.syncChallengeLadder(
            challengeID: challenge.id,
            title: challenge.title,
            enabled: !abstinence && challenge.recurrence != .none && createsMilestone
        )
        ReminderSyncPreference.set(syncToReminders, for: challenge.id)
        EventOffer.set(offersEvents, for: challenge.id)
        try? context.save()
        if abstinence {
            AbstinenceService.settle(context: context)
            let challengeID = challenge.id
            let start = challenge.startDate ?? challenge.createdAt
            Task {
                await LififyNotifications.cancel(
                    idPrefix: challengeID.uuidString,
                    keeping: AbstinenceService.notificationIDs(challengeID: challengeID, start: start)
                )
                await DailyBriefingService.scheduleAbstinence(context: context)
            }
        }
        if !abstinence && categoryKey != ChallengeCategory.sport.rawValue { ChallengeTimeService.resize(context: context) }
        if saveMessage != nil { return }

        if let externalIdentifier = challenge.externalIdentifier,
           ChallengeTimeRules.isAdopted(externalIdentifier) {
            if challenge.recurrence == .none {
                ReminderLinkStore.remove(for: externalIdentifier)
            } else {
                ReminderLinkStore.set(
                    ReminderRecurrenceMetadata(
                        recurrence: challenge.recurrence,
                        interval: 1,
                        weekdays: challenge.weekdaySet,
                        endDate: challenge.endDate
                    ),
                    for: externalIdentifier
                )
            }
            dismiss()
            return
        }

        guard syncToReminders else {
            dismiss()
            return
        }
        let linkedEvent = linkedEventID.flatMap { id in formEvents.first { $0.id == id } }
        guard let externalIdentifier = await EventKitSyncService.saveReminder(
            externalIdentifier: challenge.externalIdentifier,
            title: challenge.title,
            notes: challenge.details,
            startDate: challenge.startDate ?? .now,
            endDate: challenge.endDate,
            recurrence: challenge.recurrence,
            recurrenceInterval: 1,
            weekdays: challenge.weekdaySet,
            includesTime: EventChallengeLink.reminderIncludesTime(allDay: linkedEvent?.isAllDay ?? true)
        ) else {
            saveMessage = L(
                "Die Challenge wurde lokal gespeichert, konnte aber nicht mit Apple Erinnerungen synchronisiert werden.",
                "The challenge was saved locally but could not be synced with Apple Reminders."
            )
            return
        }
        challenge.externalIdentifier = externalIdentifier
        try? context.save()
        dismiss()
    }
}

/// Picks the weekdays of a weekly challenge.
private struct WeekdayPicker: View {
    @Binding var selection: Set<Int>
    private var labels: [String] { Calendar.current.shortWeekdaySymbols }

    var body: some View {
        HStack {
            ForEach(1...7, id: \.self) { day in
                Button {
                    if selection.contains(day) { selection.remove(day) } else { selection.insert(day) }
                } label: {
                    Text(String(labels[day - 1].prefix(1)))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(selection.contains(day) ? Color.accentColor.opacity(0.22) : Color.secondary.opacity(0.15), in: Circle())
                        .foregroundStyle(selection.contains(day) ? Color.accentColor : Color.primary)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Creates or edits a group.
private struct ChallengeGroupForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \ChallengeItem.title) private var challenges: [ChallengeItem]
    @Query(sort: \ChallengeCalendarEvent.startDate) private var events: [ChallengeCalendarEvent]
    private let existingID: UUID?
    @State private var title: String
    @State private var details: String
    @State private var selected: Set<UUID>
    @State private var loadedMembers = false
    @State private var isSaving = false

    init(group: ChallengeGroup? = nil) {
        existingID = group?.id
        _title = State(initialValue: group?.title ?? "")
        _details = State(initialValue: group?.details ?? "")
        _selected = State(initialValue: [])
    }

    var body: some View {
        NavigationStack {
            AppForm {
                Section {
                    TextField(L("Titel", "Title"), text: $title)
                    TextField(L("Beschreibung", "Description"), text: $details, axis: .vertical)
                }
                .appGlassRow()
                Section {
                    Text(slotNote)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if offered.isEmpty {
                        Text(L("Keine Challenges", "No challenges"))
                            .foregroundStyle(.secondary)
                    }
                    ForEach(offered) { challenge in
                        challengeToggle(challenge)
                    }
                } header: {
                    Text(L("Challenges", "Challenges"))
                }
                .appGlassRow()
            }
            .appGlassList()
            .navigationTitle(existingID == nil ? L("Neue Gruppe", "New group") : L("Gruppe bearbeiten", "Edit group"))
            .onAppear(perform: loadMembers)
            .onChange(of: challenges.count) { _, _ in loadMembers() }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("Abbrechen", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Speichern", "Save")) {
                        Task { await save() }
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSaving)
                }
            }
        }
    }

    private var linkedEvent: ChallengeCalendarEvent? {
        guard let existingID else { return nil }
        return events.first { $0.linkedChallengeGroupID == existingID && !$0.isReminderSuggestion }
    }

    private var slotMinutes: Int {
        guard let event = linkedEvent else { return 0 }
        return ChallengeTimeStore.plannedMinutes(for: event.id)
            ?? ChallengeTimeRules.minutes(from: event.startDate, to: event.endDate)
            ?? 0
    }

    private var usedMinutes: Int {
        selected.reduce(0) { sum, id in
            sum + (ChallengeTimeStore.minutes(for: id) ?? 0)
        }
    }

    private var remainingMinutes: Int {
        ChallengeTimeRules.remaining(slotMinutes: slotMinutes, linkedMinutes: [usedMinutes])
    }

    private var slotNote: String {
        guard linkedEvent != nil else {
            return L("Jede Challenge kann in diese Gruppe.", "Any challenge can join this group.")
        }
        return L(
            "Noch \(remainingMinutes) Minuten frei. Challenges mit Dauer passen nur, solange diese Zeit reicht.",
            "\(remainingMinutes) minutes still free. Challenges with a duration fit only while that time lasts."
        )
    }

    private var offered: [ChallengeItem] {
        challenges.filter { challenge in
            if challenge.isArchived { return false }
            if selected.contains(challenge.id) { return true }
            guard linkedEvent != nil else { return true }
            return ChallengeTimeRules.allowsTime(challenge.category)
                && !ChallengeCheckoff.isAutomatic(challenge.externalIdentifier)
                && EventRewrite.acceptsSharedEvent(challenge.recurrence)
        }
    }

    /// Loads the group's members.
    private func loadMembers() {
        guard !loadedMembers, let existingID, !challenges.isEmpty else { return }
        loadedMembers = true
        selected = Set(challenges.filter { $0.belongs(to: existingID) }.map(\.id))
    }

    /// One selectable challenge.
    private func challengeToggle(_ challenge: ChallengeItem) -> some View {
        let minutes = ChallengeTimeStore.minutes(for: challenge.id)
        let chosen = selected.contains(challenge.id)
        let canAdd = GroupJoin.canJoin(
            linkedToEvent: linkedEvent != nil,
            oneTime: challenge.recurrence == .none,
            minutes: minutes,
            remaining: remainingMinutes
        )
        return Button {
            if chosen {
                selected.remove(challenge.id)
            } else if canAdd {
                selected.insert(challenge.id)
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(challenge.title)
                    Text(ChallengeCardCopy.scheduleLine(recurrence: challenge.recurrence.label, minutes: minutes))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Group {
                    if chosen {
                        Image(systemName: "checkmark.circle.fill")
                            .appAccentForeground()
                    } else {
                        Image(systemName: "circle")
                            .foregroundStyle(Color.secondary)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(!chosen && !canAdd)
    }

    /// Saves the group and its members.
    private func save() async {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        let group: ChallengeGroup
        if let existingID,
           let found = (try? context.fetch(FetchDescriptor<ChallengeGroup>()))?.first(where: { $0.id == existingID }) {
            group = found
        } else {
            group = ChallengeGroup(title: trimmed, details: details)
            context.insert(group)
        }
        group.title = trimmed
        group.details = details
        guard existingID == nil || loadedMembers else {
            try? context.save()
            dismiss()
            return
        }
        let previous = Set(challenges.filter { $0.belongs(to: group.id) }.map(\.id))
        for challenge in challenges {
            let wants = selected.contains(challenge.id)
            let has = challenge.groupIDs.contains(group.id)
            if wants && !has {
                var ids = challenge.groupIDs
                ids.append(group.id)
                challenge.groupIDs = ids
            } else if !wants && has {
                challenge.groupIDs = GroupRemoval.remaining(challenge.groupIDs, removing: group.id)
            }
        }
        if let event = linkedEvent {
            let already = Set(ChallengeTimeStore.memberIDs(for: event.id))
            let timed = challenges.filter { challenge in
                guard selected.contains(challenge.id) else { return false }
                if already.contains(challenge.id) { return true }
                return ChallengeTimeRules.allowsTime(challenge.category)
                    && !ChallengeCheckoff.isAutomatic(challenge.externalIdentifier)
                    && EventRewrite.acceptsSharedEvent(challenge.recurrence)
            }
            ChallengeTimeStore.setMembers(timed.map(\.id), for: event.id)
            if let linked = event.linkedChallengeID, !timed.contains(where: { $0.id == linked }) {
                event.linkedChallengeID = timed.first?.id
            }
            let fresh = timed.filter { !previous.contains($0.id) }
            for challenge in fresh {
                EventGroupSync.place(challenge, on: event)
            }
            try? context.save()
            for challenge in fresh where ReminderSyncPreference.isEnabled(for: challenge.id)
                && !ChallengeTimeRules.isAdopted(challenge.externalIdentifier) {
                if let identifier = await EventKitSyncService.saveReminder(
                    externalIdentifier: challenge.externalIdentifier,
                    title: challenge.title,
                    notes: challenge.details,
                    startDate: challenge.startDate ?? event.startDate,
                    endDate: challenge.endDate,
                    recurrence: challenge.recurrence,
                    recurrenceInterval: 1,
                    weekdays: challenge.weekdaySet,
                    includesTime: EventChallengeLink.reminderIncludesTime(allDay: event.isAllDay)
                ) {
                    challenge.externalIdentifier = identifier
                }
            }
        }
        try? context.save()
        dismiss()
    }
}
