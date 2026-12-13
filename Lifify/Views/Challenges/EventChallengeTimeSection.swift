import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// Packs optional challenge estimates into one calendar slot.
/// Sport and abstinence are not offered here.
struct EventChallengeTimeSection: View {
    @Binding var memberIDs: [UUID]
    let slotMinutes: Int
    let challenges: [ChallengeItem]
    var allowsAdding: Bool = true
    @Query private var completions: [ChallengeCompletion]
    @State private var filter: ChallengeTimeFilter = .all

    private var timedChallenges: [ChallengeItem] {
        challenges.filter {
            !$0.isArchived
                && ChallengeTimeRules.allowsTime($0.category)
                && !ChallengeCheckoff.isAutomatic($0.externalIdentifier)
                && (EventRewrite.acceptsSharedEvent($0.recurrence) || memberIDs.contains($0.id))
        }
    }

    private var linkedMinutes: [Int] {
        memberIDs.compactMap { ChallengeTimeStore.minutes(for: $0) }
    }

    private var remaining: Int {
        ChallengeTimeRules.remaining(slotMinutes: slotMinutes, linkedMinutes: linkedMinutes)
    }

    private var visible: [ChallengeItem] {
        let done = Set(completions.map(\.challengeID))
        let candidates = timedChallenges.map { challenge in
            (
                id: challenge.id,
                minutes: ChallengeTimeStore.minutes(for: challenge.id),
                createdAt: challenge.createdAt,
                offered: EventOffer.isEnabled(for: challenge.id) || memberIDs.contains(challenge.id),
                finished: !memberIDs.contains(challenge.id) && !ChallengeActivity.staysOnActiveList(
                    recurrence: challenge.recurrence,
                    hasCompletion: done.contains(challenge.id)
                )
            )
        }
        let allowed = Set(ChallengeTimeRules.offeredSuggestions(candidates: candidates, already: []))
        return timedChallenges
            .filter { challenge in
                if !allowsAdding { return memberIDs.contains(challenge.id) }
                return allowed.contains(challenge.id)
            }
            .filter { challenge in
                ChallengeTimeRules.matches(filter, minutes: ChallengeTimeStore.minutes(for: challenge.id))
            }
            .sorted { $0.createdAt < $1.createdAt }
    }

    var body: some View {
        Group {
            Picker(L("Filter", "Filter"), selection: $filter) {
                ForEach(ChallengeTimeFilter.allCases) { Text($0.label).tag($0) }
            }
            LabeledContent {
                Text("\(remaining) \(L("Min", "min"))")
            } label: {
                SettingLabel(title: L("Noch frei", "Still free"), detail: L(
                "Nur einmalige Challenges teilen sich einen Termin. Er behält seine Länge, bis jede verknüpfte Challenge abgehakt ist. Dann werden die echten Dauern addiert, das Ende ist der letzte Haken, und der alte Termin wird ersetzt. Sport und Abstinenz bleiben außen vor.",
                "Only one-time challenges share an event. It keeps its length until every linked challenge is checked off. Then the real durations are added, the end is the last check-off, and the old event is replaced. Sport and abstinence stay out of this."
            ))
            }
            if visible.isEmpty {
                Text(L("Keine passende Challenge.", "No matching challenge."))
                    .foregroundStyle(.secondary)
            }
            ForEach(visible) { challenge in
                challengeToggle(challenge)
            }
        }
    }

    /// One selectable challenge for a slot.
    private func challengeToggle(_ challenge: ChallengeItem) -> some View {
        let minutes = ChallengeTimeStore.minutes(for: challenge.id)
        let selected = memberIDs.contains(challenge.id)
        return Button {
            if selected {
                memberIDs.removeAll { $0 == challenge.id }
            } else if allowsAdding {
                add(challenge)
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(challenge.title)
                    Text(minutes.map { "\($0) \(L("Min", "min"))" } ?? L("Ohne Zeit", "Without time"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Group {
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .appAccentForeground()
                    } else {
                        Image(systemName: "circle")
                            .foregroundStyle(Color.secondary)
                    }
                }
            }
        }
        .disabled(!selected && !allowsAdding)
    }

    /// Adds a challenge within the slot's minutes.
    private func add(_ challenge: ChallengeItem) {
        guard EventRewrite.acceptsSharedEvent(challenge.recurrence) else { return }
        guard !memberIDs.contains(challenge.id) else { return }
        let others = memberIDs.compactMap { id in challenges.first { $0.id == id }?.recurrence }
        guard EventRewrite.canShare(adding: challenge.recurrence, others: others) else { return }
        memberIDs.append(challenge.id)
    }
}
