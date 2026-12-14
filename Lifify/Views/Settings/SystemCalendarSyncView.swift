import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// Starts the sync with the system calendar.
struct SystemCalendarSyncView: View {
    @Environment(\.modelContext) private var context
    @Query private var events: [ChallengeCalendarEvent]
    @Query private var challenges: [ChallengeItem]
    @StateObject private var service = EventKitSyncService()
    @AppStorage(ReminderListChoice.storageKey) private var listID = ""
    @State private var lists: [ReminderListOption] = []

    /// Names the list that automatic picks.
    private var automaticTitle: String {
        let picked = ReminderListChoice.pick(from: lists, stored: nil)
        let name = lists.first { $0.id == picked }?.title ?? Strings.General.defaultList
        return "\(Strings.General.automatic) (\(name))"
    }

    var body: some View {
        AppForm {
            Section {
                Text(Strings.General.onceAccessIsAllowedLififySyncs)
                Button {
                    Task {
                        await service.sync(context: context, existingEvents: events, existingChallenges: challenges)
                    }
                } label: {
                    if service.isSyncing {
                        ProgressView()
                    } else {
                        Label(Strings.General.syncNow, systemImage: "arrow.triangle.2.circlepath")
                    }
                }
                .disabled(service.isSyncing)
            } header: {
                Text(Strings.General.systemIntegration)
            }
            .appGlassRow()
            Section {
                Picker(Strings.General.listForChallenges, selection: $listID) {
                    Text(automaticTitle).tag("")
                    ForEach(lists) { Text($0.title).tag($0.id) }
                }
            } header: {
                InfoHeader(Strings.General.reminders, info: Strings.General.lififyAddsNewChallengesToThis)
            }
            .appGlassRow()
            .task { lists = await CalendarBridge.current.reminderLists() }
            Section {
                LabeledContent(Strings.General.importedEvents, value: "\(events.filter { $0.externalIdentifier != nil && !$0.isReminderSuggestion }.count)")
                LabeledContent(Strings.General.importedReminders, value: "\(events.filter(\.isReminderSuggestion).count)")
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(Strings.General.calendarSync)
        .alert(Strings.General.sync, isPresented: Binding(
            get: { service.message != nil },
            set: { if !$0 { service.message = nil } }
        )) {
            Button("OK") { service.message = nil }
        } message: {
            Text(service.message ?? "")
        }
    }
}
