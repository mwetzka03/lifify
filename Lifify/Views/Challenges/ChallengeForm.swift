import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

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
    /// Whether a one-time challenge has a day; without one it shows in no day agenda.
    @State private var hasDay: Bool
    @State private var hasEndDate: Bool
    @State private var endDate: Date
    @State private var weekdays: Set<Int>
    /// The goal per week typed by hand; 0 follows the schedule.
    @State private var weeklyGoal: Int
    @State private var rewardCoins: Int
    @State private var streaksEnabled: Bool
    @State private var difficulty: AbstinenceDifficulty
    @State private var priority: ChallengePriority
    @State private var savings: AbstinenceSavingsDraft
    @State private var offersException: Bool
    /// Exceptions allowed per span; 0 allows any number.
    @State private var exceptionLimit: Int
    @State private var exceptionSpan: AbstinenceExceptionLimit.Span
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
        _hasDay = State(initialValue: challenge.map { $0.startDate != nil } ?? (recommendation?.startDate != nil))
        _hasEndDate = State(initialValue: challenge?.endDate != nil || reminderMetadata?.endDate != nil)
        _endDate = State(initialValue: challenge?.endDate ?? reminderMetadata?.endDate ?? Calendar.current.date(byAdding: .month, value: 1, to: .now)!)
        _weekdays = State(initialValue: challenge?.weekdaySet ?? reminderMetadata?.weekdays ?? [])
        _weeklyGoal = State(initialValue: challenge.flatMap { WeeklyTarget.manual(for: $0.id) } ?? 0)
        _rewardCoins = State(initialValue: challenge?.rewardCoins ?? ChallengeDifficulty.medium.suggestedCoins)
        _challengeDifficulty = State(initialValue: challenge.map { ChallengeDifficultyStore.difficulty(for: $0.id) } ?? .medium)
        _createsMilestone = State(initialValue: challenge.map { MilestoneStore.hasChallengeLadder($0.id) } ?? true)
        _streaksEnabled = State(initialValue: challenge.map { StreakSettings.isEnabled(for: $0.id) } ?? false)
        _difficulty = State(initialValue: challenge.map { AbstinenceSettings.difficulty(for: $0.id) } ?? .medium)
        _priority = State(initialValue: challenge?.priority ?? .medium)
        _savings = State(initialValue: AbstinenceSavingsDraft(challenge.flatMap { AbstinenceSavingsStore.savings(for: $0.id) }))
        _offersException = State(initialValue: challenge.map { AbstinenceExceptionOffer.rewardID(for: $0.id) != nil } ?? false)
        let limit = challenge.flatMap { AbstinenceExceptionLimit.limit(for: $0.id) }
        _exceptionLimit = State(initialValue: limit?.count ?? 0)
        _exceptionSpan = State(initialValue: limit?.span ?? .week)
        _durationText = State(initialValue: challenge.flatMap { ChallengeTimeStore.minutes(for: $0.id).map(String.init) } ?? "")
        _linkedEventID = State(initialValue: challenge.flatMap { ChallengeTimeStore.eventID(containing: $0.id) })
        _groupID = State(initialValue: challenge?.groupIDs.first)
        let presetIcon = Self.presetIcon(for: presetCategory)
        _icon = State(initialValue: challenge.map { IconPreferenceStore.icon(for: $0.id, fallback: presetIcon) } ?? (recommendation == nil ? presetIcon : "lightbulb"))
        _syncToReminders = State(initialValue: challenge.map { ReminderSyncPreference.isEnabled(for: $0.id) } ?? true)
        _offersEvents = State(initialValue: challenge.map { EventOffer.isEnabled(for: $0.id) } ?? true)
        _showsMoreSettings = State(initialValue: !EditorCopy.moreStartsClosed)
    }

    @State private var showsMoreSettings: Bool

    /// The symbol a new challenge of a category starts with.
    private static func presetIcon(for category: ChallengeCategory?) -> String {
        switch category {
        case .abstinence: "lungs.fill"
        case .sport: "figure.run"
        default: "target"
        }
    }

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
                    ForEach(openRecommendations) { recommendationRow($0) }
                } label: {
                    Label("\(RecommendationCopy.heading) (\(openRecommendations.count))", systemImage: "lightbulb.fill")
                }
            }
        }
    }

    /// One suggestion: title above, buttons below on one line each, so a long title never stretches them.
    private func recommendationRow(_ recommendation: ChallengeCalendarEvent) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(recommendation.title).font(.subheadline)
                Text(AppDate.numeric(recommendation.startDate)).font(.caption2).foregroundStyle(.secondary)
            }
            HStack(spacing: 12) {
                Button(Strings.Challenges.accept) { adopt(recommendation) }
                    .buttonStyle(.bordered)
                    .lineLimit(1)
                    .fixedSize()
                Button(Strings.General.dismiss, role: .destructive) {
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
            Picker(Strings.Challenges.difficulty, selection: $difficulty) {
                ForEach(AbstinenceDifficulty.allCases) { Text($0.label).tag($0) }
            }
            priorityPicker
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
            InfoHeader(Strings.Challenges.timeSteps, info: Strings.Challenges.whenTheTimerReachesAStep)
        }
        .appGlassRow()
    }

    /// Difficulty, priority, and coins of a challenge that repeats or is one-time.
    /// A new difficulty suggests its coins; the coins stay editable.
    @ViewBuilder
    private var rewardFields: some View {
        Picker(Strings.Challenges.difficulty, selection: $challengeDifficulty) {
            ForEach(ChallengeDifficulty.allCases) { Text($0.label).tag($0) }
        }
        .onChange(of: challengeDifficulty) { _, new in rewardCoins = new.suggestedCoins }
        priorityPicker
        LabeledContent(Strings.Challenges.coins) {
            TextField("0", value: $rewardCoins, format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
        }
    }

    /// The XP a check-off pays, from the coins and difficulty; it sits in the further settings.
    private var xpRow: some View {
        let xp = ExperienceRules.xp(coins: max(rewardCoins, 0), difficulty: challengeDifficulty, index: 0, recurring: recurrence != .none)
        return LabeledContent {
            Text("\(xp) XP").monospacedDigit()
        } label: {
            SettingLabel(title: Strings.Challenges.xp, detail: recurrence == .none
                ? Strings.Challenges.aCheckOffPaysTheseXp
                : Strings.Challenges.theFirstCheckOffPaysThis)
        }
    }

    /// The title names what is edited: an abstinence or a challenge, new or existing.
    private var formTitle: String {
        switch (isAbstinence, existing == nil) {
        case (true, true): Strings.Challenges.newAbstinence
        case (true, false): Strings.General.abstinence
        case (false, true): Strings.Challenges.newChallenge
        case (false, false): Strings.General.challenge
        }
    }

    /// Whether the form edits an abstinence challenge, which has its own fields.
    private var isAbstinence: Bool { categoryKey == ChallengeCategory.abstinence.rawValue }

    /// The start time and the coins per day of an abstinence challenge.
    @ViewBuilder
    private var abstinenceEssentials: some View {
        AppDateField(title: Strings.Challenges.abstinentSince, selection: $startDate, includesTime: true)
        let daily = AbstinenceRewards.dailyCoins(rewardCoins)
        LabeledContent {
            TextField("0", value: $rewardCoins, format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
        } label: {
            SettingLabel(title: Strings.Challenges.baseCoins, detail: Strings.Challenges.theTimerRunsFromAbstinentSince(daily, ExperienceRules.abstinenceDayXP))
        }
    }

    /// The streak switch: among the essentials for a repeating challenge, otherwise further down.
    private var streakToggle: some View {
        Toggle(Strings.Challenges.enableStreaks, isOn: $streaksEnabled)
    }

    /// The settings most challenges never need: description, dates, category, time, group, and links.
    @ViewBuilder
    private var advancedFields: some View {
        TextField(Strings.General.description, text: $details, axis: .vertical)
        if !isAbstinence { xpRow }
        if !isAbstinence && recurrence != .none {
            AppDateField(title: Strings.Challenges.start, selection: $startDate)
            Toggle(Strings.Challenges.endDate, isOn: $hasEndDate)
            if hasEndDate {
                AppDateField(title: Strings.Challenges.end, selection: $endDate, minimum: startDate)
            }
            Toggle(Strings.Challenges.addAsMilestone, isOn: $createsMilestone)
        }
        categoryFields
        if isAbstinence {
            exceptionToggle
            if offersException { exceptionLimitFields }
        }
        if !isAbstinence && categoryKey != ChallengeCategory.sport.rawValue {
            timeFields
        }
        linkFields
    }

    /// The switch that keeps an exception for this abstinence in the shop.
    private var exceptionToggle: some View {
        Toggle(isOn: $offersException) {
            SettingLabel(title: Strings.Challenges.exceptionInTheShop, detail: Strings.Challenges.addsTheRewardExceptionToThe)
        }
    }

    /// How many exceptions a week or month allows.
    @ViewBuilder
    private var exceptionLimitFields: some View {
        Stepper(value: $exceptionLimit, in: 0...31) {
            SettingLabel(title: Strings.Challenges.atMost, detail: Strings.Challenges.thisManyExceptionsCanBeBought)
            .badge(exceptionLimit == 0 ? Strings.Challenges.unlimited : "\(exceptionLimit)×")
        }
        if exceptionLimit > 0 {
            Picker(Strings.Challenges.span, selection: $exceptionSpan) {
                ForEach(AbstinenceExceptionLimit.Span.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
        }
    }

    /// The category picker with the button for an own category.
    @ViewBuilder
    private var categoryFields: some View {
        Picker(Strings.General.category, selection: $categoryKey) {
            ForEach(ChallengeCategory.offered) { Text($0.label).tag($0.rawValue) }
            ForEach(ChallengeCategoryStore.all()) { custom in
                Text(custom.name).tag(ChallengeCategoryStore.raw(custom.id))
            }
        }
        Button(Strings.Challenges.addCategory) { showingNewCategory = true }
    }

    /// The priority that orders the challenge within its section of the board; it sits below the difficulty.
    private var priorityPicker: some View {
        Picker(selection: $priority) {
            ForEach(ChallengePriority.allCases.reversed()) { Text($0.label).tag($0) }
        } label: {
            SettingLabel(title: Strings.Challenges.priority, detail: Strings.Challenges.priorityOrdersTheBoard)
        }
    }

    /// Streaks for one-time challenges, the Reminders switch, the group, and the event offer.
    @ViewBuilder
    private var linkFields: some View {
        if !isAbstinence {
            if recurrence == .none { streakToggle }
            // Automatic challenges keep their mark as identifier, so they never become a reminder.
            if existing?.isReadOnly != true, !ChallengeTimeRules.isAdopted(existing?.externalIdentifier),
               !ChallengeCheckoff.isAutomatic(existing?.externalIdentifier) {
                Toggle(Strings.Challenges.saveToAppleReminders, isOn: $syncToReminders)
            }
        }
        Picker(selection: $groupID) {
            Text(Strings.General.none).tag(Optional<UUID>.none)
            ForEach(groups) { Text($0.title).tag(Optional($0.id)) }
        } label: {
            SettingLabel(title: Strings.General.group, detail: Strings.Challenges.aGroupShowsSeveralChallengesAs)
        }
        if ChallengeTimeRules.allowsTime(ChallengeCategory(rawValue: categoryKey) ?? .other) {
            Toggle(isOn: $offersEvents) {
                SettingLabel(title: Strings.Challenges.suggestForEvents, detail: Strings.Challenges.whenYouAssignChallengesToA)
            }
        }
    }

    /// The duration in minutes and the event the challenge sits in.
    @ViewBuilder
    private var timeFields: some View {
        LabeledContent {
            TextField(Strings.Challenges.optional, text: $durationText)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
        } label: {
            SettingLabel(title: Strings.Challenges.durationInMinutes, detail: Strings.Challenges.theEstimatedDurationPutsTheChallenge)
        }
        NavigationLink {
            ChallengeEventPicker(selection: $linkedEventID, events: linkableEvents)
        } label: {
            LabeledContent(Strings.Challenges.event, value: linkedEventTitle)
        }
    }

    var body: some View {
        NavigationStack {
            AppForm {
                recommendationsSection
                essentialsSection
                if isAbstinence {
                    abstinenceMilestoneSections
                    AbstinenceSavingsSection(draft: $savings)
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
            .navigationTitle(formTitle)
            .onAppear(perform: separateEventGroup)
            .onChange(of: formEvents.count) { _, _ in separateEventGroup() }
            .sheet(isPresented: $showingNewCategory) {
                CustomCategoryEditor(existing: nil) { created in
                    categoryKey = ChallengeCategoryStore.raw(created.id)
                }
            }
            .toolbar { formToolbar }
        }
    }

    /// Title, symbol, and either the abstinence essentials or repetition, rewards, and streaks.
    private var essentialsSection: some View {
        Section {
            if existing?.isReadOnly == true {
                Text(Strings.Challenges.thisChallengeComesFromReminders)
                    .foregroundStyle(.secondary)
            }
            TextField(Strings.General.title, text: $title)
            SymbolPicker(title: Strings.General.icon, selection: $icon)
            let _ = categoryRevision
            if isAbstinence {
                abstinenceEssentials
            } else {
                Picker(Strings.Challenges.recurrence, selection: $recurrence) {
                    ForEach(ChallengeRecurrence.allCases) { Text($0.label).tag($0) }
                }
                if recurrence == .weekly {
                    WeekdayPicker(selection: $weekdays)
                    weeklyGoalStepper
                }
                if recurrence == .none { dayFields }
                rewardFields
                if recurrence != .none { streakToggle }
            }
        }
        .appGlassRow()
    }

    /// The day of a one-time challenge: off keeps it out of every day; a linked event sets it.
    @ViewBuilder
    private var dayFields: some View {
        Toggle(isOn: $hasDay) {
            SettingLabel(title: Strings.Challenges.onADay, detail: Strings.Challenges.onADayDetail)
        }
        if hasDay {
            AppDateField(title: Strings.Challenges.day, selection: $startDate)
        }
    }

    /// The goal per week; "Automatic" follows the weekdays or the linked calendar events.
    private var weeklyGoalStepper: some View {
        Stepper(value: $weeklyGoal, in: 0...7) {
            SettingLabel(
                title: Strings.Challenges.goalPerWeek,
                detail: Strings.Challenges.thisManyCheckOffsAWeek
            )
            .badge(weeklyGoal == 0 ? Strings.General.automatic : "\(weeklyGoal)×")
        }
    }

    /// Close, and save unless the challenge comes read-only from Reminders.
    @ToolbarContentBuilder
    private var formToolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) { Button(Strings.General.close) { dismiss() } }
        if existing?.isReadOnly != true {
            ToolbarItem(placement: .confirmationAction) {
                Button {
                    Task { await save() }
                } label: {
                    if isSaving {
                        ProgressView()
                    } else {
                        Text(Strings.General.save2)
                    }
                }
                .disabled(title.isEmpty || isSaving)
            }
        }
    }

    private var linkedEventTitle: String {
        guard let linkedEventID, let event = formEvents.first(where: { $0.id == linkedEventID }) else {
            return Strings.General.none2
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
        .sorted { first, second in
            // With a day chosen, that day's events come first, so its blocker is easy to link.
            let onDay = { (event: ChallengeCalendarEvent) in
                hasDay && recurrence == .none && Calendar.current.isDate(event.startDate, inSameDayAs: startDate)
            }
            if onDay(first) != onDay(second) { return onDay(first) }
            return first.startDate < second.startDate
        }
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

    /// Places the challenge on the chosen event, or takes it off the event it was on.
    private func assignEvent(_ challenge: ChallengeItem) {
        if let eventID = linkedEventID, let event = formEvents.first(where: { $0.id == eventID }) {
            let eventGroup = join(challenge, to: event)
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

    /// Adds the challenge to an event's members when it may share the event, joins the event's
    /// group, and moves the challenge's dates to the event.
    ///
    /// - Returns: The event's group, or `nil` when the challenge may not share the event.
    private func join(_ challenge: ChallengeItem, to event: ChallengeCalendarEvent) -> UUID? {
        let existingMembers = ChallengeTimeStore.memberIDs(for: event.id).filter { $0 != challenge.id }
        var otherIDs = existingMembers
        if let linked = event.linkedChallengeID, linked != challenge.id, !otherIDs.contains(linked) {
            otherIDs.append(linked)
        }
        let others = otherIDs.compactMap { id in formChallenges.first { $0.id == id }?.recurrence }
        guard EventRewrite.canShare(adding: challenge.recurrence, others: others) else { return nil }
        var eventGroup = event.linkedChallengeGroupID
        let members = existingMembers + [challenge.id]
        ChallengeTimeStore.setMembers(members, for: event.id)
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
        takeDates(of: challenge)
        return eventGroup
    }

    /// Shows the dates the event gave the challenge in the form.
    private func takeDates(of challenge: ChallengeItem) {
        if let placed = challenge.startDate {
            startDate = placed
            hasDay = true
        }
        weekdays = challenge.weekdaySet
        if let end = challenge.endDate {
            endDate = end
            hasEndDate = true
        } else if recurrence != .none {
            hasEndDate = false
        }
    }

    /// Validates and saves the challenge.
    @MainActor
    private func save() async {
        guard !title.isEmpty else { return }
        isSaving = true
        saveMessage = nil
        defer { isSaving = false }

        let abstinence = categoryKey == ChallengeCategory.abstinence.rawValue
        let challenge = storeFields(abstinence: abstinence)
        storeTimeAndLinks(of: challenge, abstinence: abstinence)
        try? context.save()
        if abstinence {
            rescheduleAbstinence(challenge)
        }
        if !abstinence && categoryKey != ChallengeCategory.sport.rawValue { ChallengeTimeService.resize(context: context) }
        if saveMessage != nil { return }
        if await syncReminder(of: challenge) {
            dismiss()
        }
    }

    /// Writes the form's fields and per-challenge settings into the challenge, inserting a new one
    /// and replacing the suggestion it came from.
    ///
    /// - Parameter abstinence: Whether the form describes an abstinence challenge.
    /// - Returns: The saved challenge.
    private func storeFields(abstinence: Bool) -> ChallengeItem {
        let challenge = existing ?? savedChallenge ?? ChallengeItem(
            title: title,
            externalIdentifier: sourceRecommendation?.externalIdentifier
        )
        challenge.title = title
        challenge.details = details
        challenge.categoryRaw = categoryKey
        challenge.priority = priority
        challenge.recurrence = abstinence ? .daily : recurrence
        challenge.startDate = !abstinence && recurrence == .none && !hasDay ? nil : startDate
        challenge.endDate = abstinence ? nil : (recurrence != .none && hasEndDate ? endDate : nil)
        challenge.weekdaySet = !abstinence && recurrence == .weekly ? weekdays : []
        challenge.rewardCoins = max(rewardCoins, 0)
        challenge.streakTarget = 0
        WeeklyTarget.setManual(!abstinence && recurrence == .weekly ? weeklyGoal : nil, for: challenge.id)
        storeStreakSettings(of: challenge, abstinence: abstinence)
        if existing == nil, savedChallenge == nil {
            context.insert(challenge)
            savedChallenge = challenge
        }
        if let sourceRecommendation, sourceRecommendation.modelContext != nil {
            context.delete(sourceRecommendation)
        }
        return challenge
    }

    /// Stores streaks and difficulty; an abstinence challenge has no streak and keeps its own difficulty.
    private func storeStreakSettings(of challenge: ChallengeItem, abstinence: Bool) {
        if abstinence {
            StreakSettings.setEnabled(false, for: challenge.id)
            AbstinenceService.changeDifficulty(challenge, to: difficulty, context: context)
            AbstinenceSavingsStore.set(savings.stored, for: challenge.id)
            AbstinenceExceptionOffer.set(offersException, for: challenge, context: context)
            AbstinenceExceptionLimit.set(
                offersException && exceptionLimit > 0 ? AbstinenceExceptionLimit(count: exceptionLimit, span: exceptionSpan) : nil,
                for: challenge.id
            )
        } else {
            StreakSettings.setEnabled(streaksEnabled, for: challenge.id)
            AbstinenceSettings.remove(for: challenge.id)
            ChallengeDifficultyStore.set(challengeDifficulty, for: challenge.id)
            let challengeID = challenge.id.uuidString
            Task { await LififyNotifications.cancel(idPrefix: challengeID) }
        }
    }

    /// Stores minutes, event, group, icon, milestone ladder, and the reminder and event switches.
    private func storeTimeAndLinks(of challenge: ChallengeItem, abstinence: Bool) {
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
    }

    /// Settles an abstinence challenge and replaces its notifications with the ones for its start.
    private func rescheduleAbstinence(_ challenge: ChallengeItem) {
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

    /// Keeps the challenge's Apple reminder in step: an adopted reminder only gets its repetition,
    /// otherwise the reminder is saved when the switch is on.
    ///
    /// - Returns: Whether the form may close; `false` when Reminders could not be reached.
    @MainActor
    private func syncReminder(of challenge: ChallengeItem) async -> Bool {
        if let externalIdentifier = challenge.externalIdentifier,
           ChallengeTimeRules.isAdopted(externalIdentifier) {
            updateAdoptedReminder(externalIdentifier, of: challenge)
            return true
        }
        guard syncToReminders, !ChallengeCheckoff.isAutomatic(challenge.externalIdentifier) else { return true }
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
            includesTime: EventChallengeLink.reminderIncludesTime(allDay: linkedEvent?.isAllDay ?? true),
            hasDueDate: challenge.startDate != nil
        ) else {
            saveMessage = Strings.Challenges.theChallengeWasSavedLocallyBut
            return false
        }
        challenge.externalIdentifier = externalIdentifier
        try? context.save()
        return true
    }

    /// Stores the repetition of an adopted reminder, or drops it for a one-time challenge.
    private func updateAdoptedReminder(_ externalIdentifier: String, of challenge: ChallengeItem) {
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
