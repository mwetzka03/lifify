import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// Creates or edits a group.
struct ChallengeGroupForm: View {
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
                membersSection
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

    /// The challenges that can join, with the free minutes of the group's event.
    private var membersSection: some View {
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

    /// The event the group belongs to, if any.
    private var linkedEvent: ChallengeCalendarEvent? {
        guard let existingID else { return nil }
        return events.first { $0.linkedChallengeGroupID == existingID && !$0.isReminderSuggestion }
    }

    /// The minutes of the group's event.
    private var slotMinutes: Int {
        guard let event = linkedEvent else { return 0 }
        return ChallengeTimeStore.plannedMinutes(for: event.id)
            ?? ChallengeTimeRules.minutes(from: event.startDate, to: event.endDate)
            ?? 0
    }

    /// The minutes the selected challenges take.
    private var usedMinutes: Int {
        selected.reduce(0) { sum, id in
            sum + (ChallengeTimeStore.minutes(for: id) ?? 0)
        }
    }

    /// The minutes still free in the event.
    private var remainingMinutes: Int {
        ChallengeTimeRules.remaining(slotMinutes: slotMinutes, linkedMinutes: [usedMinutes])
    }

    /// Explains which challenges fit the group.
    private var slotNote: String {
        guard linkedEvent != nil else {
            return L("Jede Challenge kann in diese Gruppe.", "Any challenge can join this group.")
        }
        return L(
            "Noch \(remainingMinutes) Minuten frei. Challenges mit Dauer passen nur, solange diese Zeit reicht.",
            "\(remainingMinutes) minutes still free. Challenges with a duration fit only while that time lasts."
        )
    }

    /// The challenges offered for the group: chosen ones and, with an event, those that fit its slot.
    private var offered: [ChallengeItem] {
        challenges.filter { challenge in
            if challenge.isArchived { return false }
            if selected.contains(challenge.id) { return true }
            guard linkedEvent != nil else { return true }
            return Self.fitsEvent(challenge)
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
            toggleLabel(challenge, minutes: minutes, chosen: chosen)
        }
        .buttonStyle(.plain)
        .disabled(!chosen && !canAdd)
    }

    /// Title and schedule of a challenge with a check circle when it is chosen.
    private func toggleLabel(_ challenge: ChallengeItem, minutes: Int?, chosen: Bool) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(challenge.title)
                Text(ChallengeCardCopy.scheduleLine(recurrence: challenge.recurrence.label, minutes: minutes))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if chosen {
                Image(systemName: "checkmark.circle.fill")
                    .appAccentForeground()
            } else {
                Image(systemName: "circle")
                    .foregroundStyle(Color.secondary)
            }
        }
    }

    /// Saves the group and its members.
    private func save() async {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        let group = storedGroup(titled: trimmed)
        // Members are written only once they were loaded, so an early save cannot empty the group.
        guard existingID == nil || loadedMembers else {
            try? context.save()
            dismiss()
            return
        }
        let previous = Set(challenges.filter { $0.belongs(to: group.id) }.map(\.id))
        updateMembership(of: group)
        if let event = linkedEvent {
            await placeMembers(on: event, previous: previous)
        }
        try? context.save()
        dismiss()
    }

    /// The edited group with the form's title and description, or a new one.
    private func storedGroup(titled trimmed: String) -> ChallengeGroup {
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
        return group
    }

    /// Adds the selected challenges to the group and takes the others out.
    private func updateMembership(of group: ChallengeGroup) {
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
    }

    /// Makes the selected challenges that fit a time slot the members of the group's event, moves
    /// new members to the event, and saves their reminders.
    ///
    /// - Parameters:
    ///   - event: The event linked to the group.
    ///   - previous: The members before this save.
    private func placeMembers(on event: ChallengeCalendarEvent, previous: Set<UUID>) async {
        let already = Set(ChallengeTimeStore.memberIDs(for: event.id))
        let timed = challenges.filter { challenge in
            guard selected.contains(challenge.id) else { return false }
            return already.contains(challenge.id) || Self.fitsEvent(challenge)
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
            await saveReminder(of: challenge, on: event)
        }
    }

    /// Saves the Apple reminder of a challenge placed on an event.
    private func saveReminder(of challenge: ChallengeItem, on event: ChallengeCalendarEvent) async {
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

    /// Says whether a challenge may sit in an event's time slot: it has minutes, is checked by
    /// hand, and may share an event.
    private static func fitsEvent(_ challenge: ChallengeItem) -> Bool {
        ChallengeTimeRules.allowsTime(challenge.category)
            && !ChallengeCheckoff.isAutomatic(challenge.externalIdentifier)
            && EventRewrite.acceptsSharedEvent(challenge.recurrence)
    }
}
