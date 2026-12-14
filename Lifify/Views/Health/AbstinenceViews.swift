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
                    Text(Strings.Health.nextBonus(next.label))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    Text(Strings.Health.everyBonusReached)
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

/// What an abstinence saved: the running run large in green, the total over all runs beside it.
struct AbstinenceSavingsCard: View {
    let summary: AbstinenceSavingsSummary
    let setting: AbstinenceSavings

    var body: some View {
        Section {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Strings.Health.thisRun).font(.caption).foregroundStyle(.secondary)
                    Text(Money.string(cents: summary.currentRun))
                        .font(.system(.title, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.green)
                        .contentTransition(.numericText())
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(Strings.Health.inTotal).font(.caption).foregroundStyle(.secondary)
                    Text(Money.string(cents: summary.total))
                        .font(.headline)
                        .monospacedDigit()
                }
            }
            .padding(.vertical, 4)
        } header: {
            InfoHeader(Strings.Health.saved, info: savingsInfo)
        }
        .appGlassRow()
    }

    /// Explains the figure with the stored price and duration.
    private var savingsInfo: String {
        let unit = setting.unitName.isEmpty ? Strings.Health.oneUnit : setting.unitName
        let hours = setting.lastsHours
        let lasts = hours.truncatingRemainder(dividingBy: 24) == 0
            ? Strings.General.days3(Int(hours / 24))
            : Strings.Health.hours(Int(hours))
        return Strings.Health.countedWithAtThatLastsSo(unit, Money.string(cents: setting.priceCents), lasts, Money.string(cents: setting.perMonth))
    }
}

/// Formats the running timer.
enum AbstinenceClockText {
    /// Formats a time span.
    static func string(_ interval: TimeInterval) -> String {
        let clock = AbstinenceRules.clock(interval)
        let time = String(format: "%02d:%02d:%02d", clock.hours, clock.minutes, clock.seconds)
        guard clock.days > 0 else { return time }
        let unit = clock.days == 1 ? Strings.Health.day : Strings.General.days2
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
                    Button(Strings.General.edit) { edited = challenge }
                }
                .sheet(item: $edited) { ChallengeForm(challenge: $0) }
                .confirmationDialog(
                    Strings.Health.resetTheTimer,
                    isPresented: $confirmingRelapse,
                    titleVisibility: .visible
                ) {
                    Button(Strings.General.reset, role: .destructive) {
                        AbstinenceService.relapse(challenge, context: context)
                    }
                    Button(Strings.General.cancel, role: .cancel) {}
                } message: {
                    Text(Strings.Health.theTimeStartsAgainAllCoins)
                }
            } else {
                ContentUnavailableView(Strings.Health.abstinenceNotFound, systemImage: "lungs.fill")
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
                        Text(Strings.General.perDay)
                        AbstinenceRewardLabel(coins: AbstinenceRewards.dailyCoins(challenge.rewardCoins), xp: ExperienceRules.abstinenceDayXP)
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 8)
            }
            .appGlassRow()
            if let saved = AbstinenceSavingsStore.summary(for: challenge, now: now),
               let setting = AbstinenceSavingsStore.savings(for: challenge.id) {
                AbstinenceSavingsCard(summary: saved, setting: setting)
            }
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
                InfoHeader(Strings.Health.bonuses, info: Strings.Health.everyReachedStepPaysItsBonus)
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
                    InfoHeader(Strings.Health.exceptions, info: Strings.Health.aRedeemedRewardDoesNotStop)
                }
                .appGlassRow()
            }
            if !relapses.isEmpty {
                Section {
                    ForEach(relapses) { relapse in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(AppDate.numeric(relapse.date)) · \(AppDate.time(relapse.date))")
                            Text(Strings.Health.thatRunLasted(AbstinenceClockText.string(relapse.lasted)))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text(Strings.Health.relapses)
                }
                .appGlassRow()
            }
            Section {
                Button(Strings.General.relapse, role: .destructive) {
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
