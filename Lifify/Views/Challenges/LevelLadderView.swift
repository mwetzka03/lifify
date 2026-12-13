import LififyChallenges
import LififyCore
import SwiftUI

/// The rank-up page behind the level card: every rank with its levels, each level's XP threshold
/// and coin reward, and for reached levels a folded tile with what earned XP in that level.
struct LevelLadderView: View {
    let entries: [LevelHistoryEntry]
    let progress: LevelProgress
    /// Opens the day-by-day history of done challenges.
    let onDayHistory: () -> Void

    @AppStyle private var style

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                Button(action: onDayHistory) {
                    LinkTileLabel { Label(L("Verlauf nach Tagen", "History by day"), systemImage: "clock.arrow.circlepath") }
                }
                .buttonStyle(.bouncy)
                .appActionTile(radius: 14)
                ForEach(ExperienceRank.allCases) { rank in
                    rankSection(rank)
                }
            }
            .padding(16)
        }
        .navigationTitle(L("Level", "Levels"))
        .navigationBarTitleDisplayMode(.inline)
        .appGlassCanvas()
    }

    /// A rank's header and its levels.
    private func rankSection(_ rank: ExperienceRank) -> some View {
        let levels = entries.filter { ExperienceRank.of(level: $0.level) == rank }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: rank.symbol).foregroundStyle(rank.color)
                Text(rank.title).appText(.section)
                Spacer()
                InfoButton(text: rankInfo(rank))
            }
            ForEach(levels) { entry in
                LevelTile(entry: entry, isCurrent: entry.level == progress.level, totalXP: progress.totalXP)
            }
        }
    }

    /// The explanation behind a rank's "i": where it starts and what it pays.
    private func rankInfo(_ rank: ExperienceRank) -> String {
        L(
            "\(rank.title) beginnt bei Level \(rank.level) (\(LevelRules.xpToReach(rank.level).formatted()) XP). Jedes neue Level zahlt 2 Coins je Level (Level 20: 40 Coins), der Aufstieg in den Rang zusätzlich \(rank.bonusCoins.formatted()) Coins. Die Stufen IV bis I teilen die Level eines Rangs in vier gleiche Teile.",
            "\(rank.title) starts at level \(rank.level) (\(LevelRules.xpToReach(rank.level).formatted()) XP). Every new level pays 2 coins per level (level 20: 40 coins), and reaching the rank pays \(rank.bonusCoins.formatted()) coins more. Tiers IV to I split a rank's levels into four even parts."
        )
    }
}

/// One level: a folded tile once reached, with the challenges, abstinence steps, and milestones
/// that earned XP in it; a plain row with the XP still missing while it is ahead.
private struct LevelTile: View {
    let entry: LevelHistoryEntry
    let isCurrent: Bool
    let totalXP: Int

    @AppStyle private var style

    var body: some View {
        Group {
            if entry.items.isEmpty {
                header.padding(12)
            } else {
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(entry.items) { item in itemRow(item) }
                    }
                    .padding(.top, 6)
                } label: {
                    header
                }
                .tint(style.accent)
                .padding(12)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isCurrent ? style.accent.opacity(0.12) : Color.clear, in: RoundedRectangle(cornerRadius: 14))
        .appGlassCard(radius: 14)
        .opacity(entry.isReached ? 1 : 0.55)
    }

    /// Level, tier, threshold, and the day reached or the XP still missing.
    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: entry.isReached ? "checkmark.seal.fill" : "lock.fill")
                .foregroundStyle(entry.isReached ? style.accent : Color.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text("Level \(entry.level)").font(.headline)
                Text(ExperienceRank.label(level: entry.level)).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(entry.threshold.formatted()) XP").font(.subheadline.monospacedDigit())
                Text(statusText).font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }
        }
        .foregroundStyle(.primary)
    }

    /// When the level was reached, that it is the current one, or how much XP is missing.
    private var statusText: String {
        if isCurrent { return L("Aktuelles Level", "Current level") }
        if let reached = entry.reachedAt { return AppDate.numeric(reached) }
        if entry.isReached { return L("Start", "Start") }
        return L("noch \((entry.threshold - totalXP).formatted()) XP · +\(LevelRules.coins(for: entry.level)) Coins",
                 "\((entry.threshold - totalXP).formatted()) XP to go · +\(LevelRules.coins(for: entry.level)) coins")
    }

    /// One source of XP within the level, with how often it paid.
    private func itemRow(_ item: LevelHistoryItem) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol(item.source))
                .font(.caption)
                .foregroundStyle(style.accent)
                .frame(width: 18)
            Text(item.count > 1 ? "\(item.title) ×\(item.count)" : item.title)
                .font(.subheadline)
                .lineLimit(2)
            Spacer()
            Text("+\(item.xp.formatted()) XP")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(style.accent)
        }
    }

    /// The symbol of where XP came from.
    private func symbol(_ source: ExperienceEvent.Source) -> String {
        switch source {
        case .challenge: "target"
        case .abstinence: "leaf.fill"
        case .milestone: "flag.checkered"
        }
    }
}
