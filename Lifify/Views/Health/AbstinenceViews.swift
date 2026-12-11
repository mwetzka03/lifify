import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// The running timer on an abstinence card.
struct AbstinenceSummary: View {
    let challenge: ChallengeItem
    @Environment(\.modelContext) private var context
    @AppStorage(AbstinenceSettings.revisionKey) private var revision = 0
    @AppStorage(AppClock.modeKey) private var developerMode = false
    @AppStorage(AppClock.dayKey) private var developerDay = 0.0

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let now = AppClock.now
            let _ = revision
            let _ = developerMode
            let _ = developerDay
            summary(now)
                .task(id: settleToken(now)) {
                    AbstinenceService.settle(context: context)
                }
        }
    }

    /// The card's content.
    private func summary(_ now: Date) -> some View {
        let start = challenge.startDate ?? challenge.createdAt
        let elapsed = AbstinenceRules.elapsed(from: start, to: now)
        let difficulty = AbstinenceSettings.difficulty(for: challenge.id)
        return HStack(spacing: 12) {
            AppSymbolImage(name: IconPreferenceStore.icon(for: challenge.id, fallback: "lungs.fill"))
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(challenge.title)
                    .foregroundStyle(.primary)
                Text("\(difficulty.label) · \(AbstinenceClockText.string(elapsed))")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                if let next = AbstinenceMilestone.allCases.first(where: { now < $0.due(from: start) }) {
                    Text(L("Nächster Bonus: \(next.label)", "Next bonus: \(next.label)"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    Text(L("Alle Boni erreicht", "Every bonus reached"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            AbstinenceRewardLabel(coins: AbstinenceRewards.dailyCoins(challenge.rewardCoins), xp: ExperienceRules.abstinenceDayXP)
                .font(.caption)
        }
    }

    /// Changes when a settlement is due.
    private func settleToken(_ now: Date) -> String {
        let start = challenge.startDate ?? challenge.createdAt
        let reached = AbstinenceRules.reached(start: start, now: now).map(\.rawValue).joined(separator: ",")
        let days = AbstinenceRules.clock(AbstinenceRules.elapsed(from: start, to: now)).days
        return "\(days):\(reached)"
    }
}

/// Formats the running timer.
enum AbstinenceClockText {
    /// Formats a time span.
    static func string(_ interval: TimeInterval) -> String {
        let clock = AbstinenceRules.clock(interval)
        let time = String(format: "%02d:%02d:%02d", clock.hours, clock.minutes, clock.seconds)
        guard clock.days > 0 else { return time }
        let unit = clock.days == 1 ? L("Tag", "day") : L("Tage", "days")
        return "\(clock.days) \(unit) \(time)"
    }
}

/// Details of an abstinence challenge.
struct AbstinenceDetailView: View {
    let challengeID: UUID
    @Environment(\.modelContext) private var context
    @Query private var challenges: [ChallengeItem]
    @AppStorage(AbstinenceSettings.revisionKey) private var revision = 0
    @AppStorage(AppClock.modeKey) private var developerMode = false
    @AppStorage(AppClock.dayKey) private var developerDay = 0.0
    @State private var confirmingRelapse = false
    @State private var edited: ChallengeItem?

    private var challenge: ChallengeItem? {
        challenges.first { $0.id == challengeID }
    }

    var body: some View {
        Group {
            if let challenge {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    let now = AppClock.now
                    let _ = revision
                    let _ = developerMode
                    let _ = developerDay
                    detail(challenge, now: now)
                        .task(id: settleToken(challenge, now)) {
                            AbstinenceService.settle(context: context)
                        }
                }
                .appGlassList()
                .navigationTitle(challenge.title)
                .toolbar {
                    Button(L("Bearbeiten", "Edit")) { edited = challenge }
                }
                .sheet(item: $edited) { ChallengeForm(challenge: $0) }
                .confirmationDialog(
                    L("Timer zurücksetzen?", "Reset the timer?"),
                    isPresented: $confirmingRelapse,
                    titleVisibility: .visible
                ) {
                    Button(L("Zurücksetzen", "Reset"), role: .destructive) {
                        AbstinenceService.relapse(challenge, context: context)
                    }
                    Button(L("Abbrechen", "Cancel"), role: .cancel) {}
                } message: {
                    Text(L(
                        "Die Zeit startet neu. Alle Coins und XP dieses Laufs werden abgezogen, höchstens bis dein Guthaben bei 0 ist. Die Boni kannst du im neuen Lauf wieder erreichen.",
                        "The time starts again. All coins and XP of this run are taken back, at most until your balance is 0. You can reach the bonuses again on the new run."
                    ))
                }
            } else {
                ContentUnavailableView(L("Abstinenz nicht gefunden", "Abstinence not found"), systemImage: "lungs.fill")
            }
        }
    }

    /// The detail content.
    private func detail(_ challenge: ChallengeItem, now: Date) -> some View {
        let start = challenge.startDate ?? challenge.createdAt
        let elapsed = AbstinenceRules.elapsed(from: start, to: now)
        let difficulty = AbstinenceSettings.difficulty(for: challenge.id)
        let relapses = AbstinenceSettings.relapses(for: challenge.id)
        let exceptions = AbstinenceSettings.exceptions(for: challenge.id)
        return List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text(AbstinenceClockText.string(elapsed))
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text(difficulty.label)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 4) {
                        Text(L("Pro Tag", "Per day"))
                        AbstinenceRewardLabel(coins: AbstinenceRewards.dailyCoins(challenge.rewardCoins), xp: ExperienceRules.abstinenceDayXP)
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 8)
            }
            .appGlassRow()
            Section {
                ForEach(AbstinenceMilestone.allCases) { milestone in
                    let reached = now >= milestone.due(from: start)
                    let coins = MilestoneBonus.abstinenceCoins(milestone, difficulty)
                    let xp = MilestoneBonus.scaled(ExperienceRules.abstinenceStepXP(milestone), difficulty)
                    HStack {
                        Image(systemName: reached ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(reached ? Color.green : Color.secondary)
                        Text(milestone.label)
                        Spacer()
                        AbstinenceRewardLabel(coins: coins, xp: xp)
                            .foregroundStyle(reached ? .primary : .secondary)
                    }
                }
            } header: {
                Text(L("Boni", "Bonuses"))
            } footer: {
                Text(L(
                    "Jede erreichte Stufe zahlt ihren Bonus, nicht nur die höchste; die Schwierigkeit erhöht ihn. Ein Rückfall nimmt alle Coins und XP dieses Laufs zurück.",
                    "Every reached step pays its bonus, not only the highest; the difficulty raises it. A relapse takes back all coins and XP of this run."
                ))
            }
            .appGlassRow()
            if !exceptions.isEmpty {
                Section {
                    ForEach(exceptions) { exception in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(exception.rewardTitle)
                            Text("\(AppDate.numeric(exception.date)) · \(AppDate.time(exception.date))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text(L("Ausnahmen", "Exceptions"))
                } footer: {
                    Text(L(
                        "Eine eingelöste Belohnung stoppt den Timer nicht.",
                        "A redeemed reward does not stop the timer."
                    ))
                }
                .appGlassRow()
            }
            if !relapses.isEmpty {
                Section {
                    ForEach(relapses) { relapse in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(AppDate.numeric(relapse.date)) · \(AppDate.time(relapse.date))")
                            Text(L(
                                "Der Lauf dauerte \(AbstinenceClockText.string(relapse.lasted))",
                                "That run lasted \(AbstinenceClockText.string(relapse.lasted))"
                            ))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text(L("Rückfälle", "Relapses"))
                }
                .appGlassRow()
            }
            Section {
                Button(L("Rückfall", "Relapse"), role: .destructive) {
                    confirmingRelapse = true
                }
            }
            .appGlassRow()
        }
    }

    /// Changes when a settlement is due.
    private func settleToken(_ challenge: ChallengeItem, _ now: Date) -> String {
        let start = challenge.startDate ?? challenge.createdAt
        let reached = AbstinenceRules.reached(start: start, now: now).map(\.rawValue).joined(separator: ",")
        let days = AbstinenceRules.clock(AbstinenceRules.elapsed(from: start, to: now)).days
        return "\(days):\(reached)"
    }
}

/// Coins and XP of an abstinence reward side by side.
struct AbstinenceRewardLabel: View {
    let coins: Int
    let xp: Int
    @AppStyle private var style

    var body: some View {
        HStack(spacing: 6) {
            CoinAmountView(amount: coins, showsPlus: true)
            // XP use the style color, as on every challenge card.
            Text("+\(xp) XP")
                .fontWeight(.semibold)
                .foregroundStyle(style.accent)
                .monospacedDigit()
        }
    }
}
