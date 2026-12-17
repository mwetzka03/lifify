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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var transactions: [CoinTransaction]
    /// Changes when a suggestion is dismissed, so the list refreshes.
    @State private var showsMilestones = false
    @State private var newLadder: MilestoneLadder?
    @State private var ladderRevision = 0
    @EnvironmentObject private var workouts: WorkoutStore
    @State private var model = ChallengeBoardModel()
    @State private var showingHistory = false
    @State private var showingLevels = false
    @State private var createCategory: ChallengeCategory?
    @State private var showingNewGroup = false
    @State private var edited: ChallengeItem?
    @State private var editedGroup: ChallengeGroup?
    @State private var showingShop = false
    @State private var showingWallet = false
    @State private var pendingDuration: PendingDuration?
    /// The tapped challenge waiting for its yes.
    @State private var checkOff: CheckOffRequest?
    @State private var expandedGroups: Set<UUID> = []
    @State private var groupPendingDelete: ChallengeGroup?
    @AppStorage(StreakSettings.revisionKey) private var streakRevision = 0
    @AppStorage(ChallengeCategoryStore.revisionKey) private var categoryRevision = 0
    @AppStorage(AppClock.modeKey) private var developerMode = false
    @AppStorage(AppClock.dayKey) private var developerDay = 0.0
    @AppStorage(ChallengePinStore.revisionKey) private var pinRevision = 0
    @AppStorage(ChallengeGroupPinStore.revisionKey) private var groupPinRevision = 0
    @AppStorage(WorkoutLinkStore.revisionKey) private var workoutLinkRevision = 0
    @AppStyle private var style

    var body: some View {
        VStack(spacing: 0) {
            CapsuleSwitch(
                items: [(Strings.General.challenges, "target"), (Strings.Challenges.milestones, "flag.checkered")],
                selection: pageSelection
            )
            .padding([.horizontal, .top], 16)
            .padding(.bottom, 8)
            // A sideways swipe turns between challenges and milestones, like the switch above.
            TabView(selection: pageSelection) {
                page { challengeBoard }
                    // A check-off moves its card into the done state and section with a short spring.
                    .animation(reduceMotion ? nil : AppMotion.quick, value: completions.count)
                    .overlay {
                        if visibleChallengesEmpty {
                            ContentUnavailableView(Strings.Challenges.noChallenges, systemImage: "target")
                        }
                    }
                    .tag(0)
                page { milestoneBoard }.tag(1)
            }
            .swipePages()
        }
        .onChange(of: completions.count) {
            ProgressionService.settle(context: context, sessions: workouts.sessions)
        }
        .toolbar {
            leadingChallengeLinks
            ToolbarItem(placement: .topBarTrailing) { createMenu }
        }
        .modifier(ChallengeBoardPresentations(board: self))
        .confirmsCheckOff($checkOff) { finish($0.challenge, on: $0.date) }
        .navigationDestination(isPresented: $showingShop) { ShopView() }
        .navigationDestination(isPresented: $showingWallet) { WalletView() }
        .navigationDestination(isPresented: $showingLevels) { levelScreen }
        .appGlassCanvas()
        .onAppear { commitSimulatedDay() }
        .onChange(of: developerDay) { commitSimulatedDay() }
        .onChange(of: developerMode) { commitSimulatedDay() }
    }

    /// The page on screen for the switch and the swipe: 0 challenges, 1 milestones.
    private var pageSelection: Binding<Int> {
        Binding(get: { showsMilestones ? 1 : 0 }, set: { showsMilestones = $0 == 1 })
    }

    /// One page in its own scroll view, with the level card on top.
    private func page<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                LevelCard(
                    progress: LevelRules.progress(totalXP: ExperienceRules.total(challenges: challenges, completions: completions)),
                    challenges: challenges,
                    completions: completions,
                    onLevels: { showingLevels = true }
                )
                content()
            }
            .padding([.horizontal, .bottom], 16)
            .padding(.top, 8)
        }
    }

    /// The milestone ladders and abstinence runs.
    private var milestoneBoard: some View {
        MilestoneBoard(
            values: ProgressionService.values(context: context, sessions: workouts.sessions),
            available: ProgressionService.availableKinds(context: context),
            abstinence: challenges.filter { $0.category == .abstinence && !$0.isArchived }
        )
        .id(ladderRevision)
    }

    /// The pinned board, the category sections, and the loose groups.
    @ViewBuilder
    private var challengeBoard: some View {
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

    /// The plus menu that creates challenges, milestones, and groups.
    private var createMenu: some View {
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

    /// Asks for the real minutes of a finished challenge and books the check-off with them.
    private func durationSheet(_ pending: PendingDuration) -> some View {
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

    /// The sheets and alerts of the board: forms for challenges, groups, and ladders, the duration
    /// question, and the question how to delete a group.
    private struct ChallengeBoardPresentations: ViewModifier {
        let board: ChallengesView

        func body(content: Content) -> some View {
            content
                .sheet(item: board.$createCategory) { category in
                    ChallengeForm(challenge: nil, presetCategory: category)
                }
                .sheet(isPresented: board.$showingNewGroup) { ChallengeGroupForm() }
                .sheet(item: board.$newLadder, onDismiss: {
                    board.ladderRevision += 1
                    board.showsMilestones = true
                }) { MilestoneLadderForm(ladder: $0) }
                .sheet(item: board.$editedGroup) { ChallengeGroupForm(group: $0) }
                .sheet(item: board.$edited) { ChallengeForm(challenge: $0) }
                .sheet(item: board.$pendingDuration) { board.durationSheet($0) }
                .alert(
                    Strings.Challenges.deleteTheGroup,
                    isPresented: Binding(
                        get: { board.groupPendingDelete != nil },
                        set: { if !$0 { board.groupPendingDelete = nil } }
                    ),
                    presenting: board.groupPendingDelete
                ) { group in
                    Button(Strings.Challenges.deleteChallengesToo, role: .destructive) {
                        board.removeGroup(group, challengesToo: true)
                    }
                    Button(Strings.Challenges.groupOnly) {
                        board.removeGroup(group, challengesToo: false)
                    }
                    Button(Strings.General.cancel, role: .cancel) {}
                } message: { group in
                    Text(board.groupDeleteMessage(group))
                }
        }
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
                    Text(Strings.Challenges.shop)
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

    /// The board's sections; each lists its challenges by priority, then by title.
    private var activeSections: [ChallengeSections.Section] {
        let _ = categoryRevision
        return ChallengeSections.make(
            challenges: filteredChallenges.map {
                ChallengeSections.Challenge(id: $0.id, categoryRaw: $0.categoryRaw, title: $0.title, priority: $0.priority)
            },
            customs: ChallengeCategoryStore.all().map {
                ChallengeSections.Custom(id: $0.id, name: $0.name, separate: $0.separate)
            }
        )
    }

    /// The title of a section.
    private func sectionTitle(_ section: ChallengeSections.Section) -> String {
        switch section.id {
        case "abstinence": return Strings.General.abstinence
        case "sport": return Strings.General.sport
        case "rest": return Strings.General.more
        default:
            return ChallengeCategoryStore.all().first { $0.id.uuidString == section.id }?.name
                ?? Strings.General.more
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
        return VStack(alignment: .leading, spacing: 8) {
            Text(Strings.Challenges.pinned)
                .appText(.section)
            if !cards.isEmpty {
                PairedCards(items: cards) { challengeCard($0) }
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
            Text(Strings.Challenges.groups)
                .appText(.section)
            VStack(spacing: 10) {
                ForEach(looseGroups) { group in
                    groupCard(group)
                }
            }
        }
    }

    /// The finished challenges by day and the abstinence runs, opened from the toolbar.
    /// The rank-up page with every level through Legend and what earned XP in each.
    private var levelScreen: some View {
        let events = ExperienceTimeline.events(challenges: challenges, completions: completions)
        let total = events.reduce(0) { $0 + $1.xp }
        return LevelLadderView(
            entries: ExperienceTimeline.levels(events: events, through: ExperienceRank.legend.level),
            progress: LevelRules.progress(totalXP: total),
            onDayHistory: { showingHistory = true }
        )
        .navigationDestination(isPresented: $showingHistory) { historyScreen }
    }

    /// The done challenges and abstinence runs day by day, newest first.
    private var historyScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                completedBoard
            }
            .padding(16)
        }
        .overlay {
            if historyDays.isEmpty && abstinenceHistory.isEmpty {
                ContentUnavailableView(Strings.Challenges.nothingDoneYet, systemImage: "clock.arrow.circlepath")
            }
        }
        .appGlassCanvas()
        .navigationTitle(Strings.Challenges.history)
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private var completedBoard: some View {
        if !abstinenceHistory.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(Strings.General.abstinence)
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
                // Two per row like the board; a lone check-off of a day fills the row.
                PairedCards(items: day.entries) { historyRow($0) }
            }
        }
    }

    /// A group with its members.
    private func groupCard(_ group: ChallengeGroup) -> some View {
        let _ = groupPinRevision
        let listed = listedGroupMembers(group)
        let open = expandedGroups.contains(group.id)
        return VStack(alignment: .leading, spacing: 10) {
            groupSummary(group, listed: listed, open: open)
                .contentShape(Rectangle())
                .onTapGesture {
                    if open {
                        expandedGroups.remove(group.id)
                    } else {
                        expandedGroups.insert(group.id)
                    }
                }
                .contextMenu { groupMenu(group, isEmpty: listed.isEmpty) }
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

    /// The head of a group card: title, pin, coins, calendar caption, and, when closed, the first members.
    private func groupSummary(_ group: ChallengeGroup, listed: [ChallengeItem], open: Bool) -> some View {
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
            if let calendarCaption = groupCalendarCaption(group) {
                Text(calendarCaption)
                    .font(.caption)
                    .foregroundStyle(themeAccent)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !open {
                groupPreview(listed)
            }
        }
    }

    /// The first three members of a closed group and how many more there are.
    @ViewBuilder
    private func groupPreview(_ listed: [ChallengeItem]) -> some View {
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

    /// Edit, pin, and delete for a group; an empty group is deleted without asking.
    @ViewBuilder
    private func groupMenu(_ group: ChallengeGroup, isEmpty: Bool) -> some View {
        Button {
            editedGroup = group
        } label: {
            Label(Strings.General.edit, systemImage: "pencil")
        }
        groupPinButton(group)
        Button(role: .destructive) {
            if isEmpty {
                removeGroup(group, challengesToo: false)
            } else {
                groupPendingDelete = group
            }
        } label: {
            Label(Strings.General.delete, systemImage: "trash")
        }
    }

    /// One member inside a group.
    @ViewBuilder
    private func groupMemberCard(_ challenge: ChallengeItem) -> some View {
        if isFinished(challenge), challenge.recurrence == .none {
            VStack(alignment: .leading, spacing: 8) {
                ChallengeTileHeader(iconOwner: challenge.id, title: challenge.title, titleStyle: .secondary) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                challengeMeta(challenge)
                Text(Strings.General.done)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .equalPairCard(radius: 18)
            .opacity(0.7)
            .contextMenu { editMenu(challenge) }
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
                pinned ? Strings.Challenges.unpin : Strings.Challenges.pin,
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
            PairedCards(items: cards) { challengeCard($0) }
        }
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
        let days = span.dayCount == 1 ? Strings.Challenges.n1Day : "\(span.dayCount) \(Strings.General.days2)"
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
            if let challenge { editMenu(challenge) }
        }
    }

    /// One finished challenge in the history, with the same lines as its tile: repetition, calendar
    /// link, and the XP and coins of that check-off, without a streak.
    private func historyRow(_ entry: ChallengeHistoryEntry) -> some View {
        let challenge = challenges.first { $0.id == entry.challengeID }
        return Button {
            guard let challenge, !challenge.isReadOnly else { return }
            askCheckOff(challenge, on: entry.date)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                ChallengeTileHeader(iconOwner: entry.challengeID, title: entry.title) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(themeAccent)
                }
                if let challenge {
                    challengeMeta(
                        challenge,
                        doneNote: Strings.Challenges.doneOn(AppDate.numeric(entry.date)),
                        historyDate: entry.date
                    )
                } else {
                    Text(Strings.Challenges.doneOn(AppDate.numeric(entry.date)))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .equalPairCard(radius: 18)
        }
        .buttonStyle(.plain)
        .disabled(challenge?.isReadOnly == true)
        .contextMenu {
            if let challenge { editMenu(challenge) }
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
            editMenu(challenge)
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

    /// Asks before a tap checks a challenge off or takes the check-off back.
    private func askCheckOff(_ challenge: ChallengeItem, on date: Date) {
        let preview = ChallengeFinish.preview(
            challenge: challenge, on: date, completions: completions, transactions: transactions, events: calendarEvents
        )
        checkOff = CheckOffRequest(challenge: challenge, date: date, preview: preview)
    }

    /// Checks a challenge off after the yes, asking for minutes when a slot finishes.
    private func finish(_ challenge: ChallengeItem, on date: Date) {
        if let minutes = ChallengeFinish.begin(
            challenge: challenge, on: date, completions: completions,
            transactions: transactions, events: calendarEvents, context: context
        ) {
            pendingDuration = PendingDuration(challenge: challenge, date: date, suggested: minutes)
        }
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
                pinned ? Strings.Challenges.unpin : Strings.Challenges.pin,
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
        let (handLocked, note) = handLock(challenge)
        return VStack(alignment: .leading, spacing: 8) {
            ChallengeTileHeader(
                iconOwner: challenge.id, title: challenge.title,
                titleStyle: gray ? Color.secondary : Color.primary, pinned: ChallengePinStore.contains(challenge.id)
            ) {
                if ChallengeBoard.showsCheckCircle(allowsHand: !handLocked) {
                    CheckCircleSymbol(done: doneToday)
                        .foregroundStyle(gray ? Color.secondary : themeAccent)
                }
            }
            challengeMeta(
                challenge,
                note: note,
                doneNote: gray ? Strings.Challenges.doneToday : nil
            )
        }
        .padding(12)
        .equalPairCard(radius: 18)
        .opacity(gray ? 0.55 : 1)
        .contentShape(Rectangle())
        .onTapGesture {
            guard !challenge.isReadOnly, !handLocked else { return }
            askCheckOff(challenge, on: AppClock.now)
        }
        .contextMenu {
            editMenu(challenge)
            pinButton(challenge)
        }
    }

    /// Edit and delete for a challenge's context menu.
    @ViewBuilder
    private func editMenu(_ challenge: ChallengeItem) -> some View {
        Button {
            edited = challenge
        } label: {
            Label(Strings.General.edit, systemImage: "pencil")
        }
        deleteButton(challenge)
    }

    /// Whether a challenge can only be checked by its training or a Health value, and the note that says why.
    private func handLock(_ challenge: ChallengeItem) -> (locked: Bool, note: String?) {
        let workouts = WorkoutLinkStore.planIDs(forChallenge: challenge.id).count
        let locked = !ChallengeCheckoff.allowsHand(
            category: challenge.category,
            linkedWorkouts: workouts,
            followsNutrition: ChallengeCheckoff.isAutomatic(challenge.externalIdentifier)
        )
        return (locked, ChallengeCheckoff.lockCaption(identifier: challenge.externalIdentifier, linkedWorkouts: workouts))
    }

    /// Deletes a challenge, or for steps and nutrition points to the switch in the settings, because
    /// those challenges come and go only with their switch.
    @ViewBuilder
    private func deleteButton(_ challenge: ChallengeItem) -> some View {
        if ChallengeCheckoff.canDelete(challenge.externalIdentifier) {
            Button(role: .destructive) {
                deleteChallenge(challenge)
            } label: {
                Label(Strings.General.delete, systemImage: "trash")
            }
        } else {
            Button {} label: {
                Label(Strings.Challenges.turnOffInSettings, systemImage: "gearshape")
            }
            .disabled(true)
        }
    }

    /// Deletes a challenge with its completions, coins, and links.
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
        AbstinenceExceptionOffer.set(false, for: challenge, context: context)
        WeeklyTarget.setManual(nil, for: challenge.id)
        AbstinenceExceptionLimit.set(nil, for: challenge.id)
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
            return Strings.Challenges.theLinkToTheCalendarIs
        }
        return Strings.Challenges.shouldTheChallengesInTheGroup
    }

    /// Deletes a group, optionally with its challenges.
    private func removeGroup(_ group: ChallengeGroup, challengesToo: Bool) {
        let members = challenges.filter { $0.belongs(to: group.id) }
        unlinkEvents(of: group, memberIDs: Set(members.map(\.id)))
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

    /// Takes a group and its members off the calendar events they were placed on.
    private func unlinkEvents(of group: ChallengeGroup, memberIDs: Set<UUID>) {
        for event in calendarEvents where event.linkedChallengeGroupID == group.id {
            event.linkedChallengeGroupID = nil
            if let linked = event.linkedChallengeID, memberIDs.contains(linked) {
                event.linkedChallengeID = nil
            }
            let remaining = ChallengeTimeStore.memberIDs(for: event.id).filter { !memberIDs.contains($0) }
            ChallengeTimeStore.setMembers(remaining, for: event.id)
        }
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
        let left = metaLines(challenge, linked: linked, note: note, doneNote: doneNote)
        let parts = rewardParts(challenge, own: own, historyDate: historyDate)
        // The text has more than its schedule line, so the tile is tall enough for a column.
        let tall = note != nil || doneNote != nil || !linked.isEmpty
        // Side by side when everything fits on one line. Otherwise a tall text gets the rewards as
        // a column on the right; a short one gets them as one row below, so a half-width tile does
        // not grow just for the rewards.
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                left.fixedSize()
                Spacer(minLength: 8)
                HStack(spacing: 8) { parts }.fixedSize()
            }
            if tall {
                HStack(alignment: .top, spacing: 8) {
                    left
                    Spacer(minLength: 8)
                    VStack(alignment: .trailing, spacing: 2) { parts }.fixedSize()
                }
            } else {
                VStack(alignment: .trailing, spacing: 4) {
                    left.frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 8) { parts }.fixedSize()
                }
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    /// The text column of a tile: schedule with minutes, the linked events, and the notes.
    private func metaLines(_ challenge: ChallengeItem, linked: [ChallengeCalendarEvent], note: String?, doneNote: String?) -> some View {
        let minutes = ChallengeTimeStore.minutes(for: challenge.id)
        let caption = ChallengeRowCaption.text(
            priority: challenge.priority,
            recurrence: RecurrenceText.parts(for: challenge),
            minutes: minutes
        )
        return VStack(alignment: .leading, spacing: 2) {
            scheduleText(caption, minutes: minutes)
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
    }

    /// XP, coins, and streak of a tile: what the next check-off pays, or for the history what one
    /// check-off paid. The history leaves the streak out: next to an old check-off it reads like
    /// today's streak, which may have run out or grown since.
    private func rewardParts(_ challenge: ChallengeItem, own: [ChallengeCompletion], historyDate: Date?) -> ChallengeRewardParts {
        let streak = historyDate == nil && StreakSettings.isEnabled(for: challenge.id)
            ? ChallengeService.status(for: challenge, endingOn: AppClock.now, completions: own, events: calendarEvents).count
            : nil
        let xp: Int? = challenge.category == .abstinence ? nil : historyDate.map {
            ExperienceRules.paidXP(of: challenge, on: $0, completions: own)
        } ?? ExperienceRules.nextXP(of: challenge, completions: own)
        let coins = historyDate.map { earnedCoins(challenge.id, on: $0) ?? 0 }
            ?? ChallengeService.projectedCoins(challenge: challenge, on: AppClock.now, completions: own, events: calendarEvents)
        return ChallengeRewardParts(xp: xp, coins: coins, streak: streak, accent: themeAccent)
    }

    /// The accent color of the chosen style and appearance.
    private var themeAccent: Color {
        style.accent
    }

    /// The caption line with its minutes highlighted. The minutes are always the last part, so
    /// they are found from the last separator before them, or from the text alone as a fallback.
    @ViewBuilder
    private func scheduleText(_ schedule: String, minutes: Int?) -> some View {
        let label = minutes.map { ChallengeCardCopy.minutesLabel($0) } ?? ""
        let start = label.isEmpty ? nil : (
            schedule.range(of: ChallengeRowCaption.separator + label, options: .backwards)?.lowerBound
                ?? schedule.range(of: label, options: .backwards)?.lowerBound
        )
        if let start {
            let head = String(schedule[..<start])
            let tail = String(schedule[start...])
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
                Text("\(streak)").monospacedDigit().rollingNumber(streak)
            }
            .foregroundStyle(.orange)
        }
    }
}

/// The top line of a challenge tile: the chosen symbol, the title, an optional pin, and a trailing mark.
private struct ChallengeTileHeader<Trailing: View>: View {
    let iconOwner: UUID
    let title: String
    var titleStyle: Color = .primary
    var pinned = false
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            AppSymbolImage(name: IconPreferenceStore.icon(for: iconOwner, fallback: "target"))
                .frame(width: 28, height: 28)
            Text(title)
                .foregroundStyle(titleStyle)
                .lineLimit(2)
            if pinned {
                Image(systemName: "pin.fill")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            trailing
        }
    }
}
