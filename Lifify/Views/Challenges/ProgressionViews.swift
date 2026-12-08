import LififyChallenges
import LififyCore
import SwiftData
import SwiftUI

/// The level card on top of Challenges: rank, level, and the way to the next level and rank.
struct LevelCard: View {
    let progress: LevelProgress

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: progress.rank.symbol)
                    .font(.title2)
                    .appAccentForeground()
                    .frame(width: 44, height: 44)
                    .appTintedPlate(radius: 12)
                VStack(alignment: .leading, spacing: 2) {
                    Text(progress.rank.title).font(.headline)
                    Text("Level \(progress.level) · \(progress.totalXP.formatted()) XP")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Spacer()
            }
            ProgressView(value: progress.fraction)
                .appAccentTint()
            HStack {
                Text("\(progress.xpIntoLevel.formatted()) / \(progress.xpForLevel.formatted()) XP")
                Spacer()
                if let next = ExperienceRank.next(after: progress.level) {
                    Text(L("\(next.title) ab Level \(next.level)", "\(next.title) at level \(next.level)"))
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .monospacedDigit()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appGlassCard(radius: 18)
    }
}

/// The milestones: the person's ladders with their next step, and the abstinence steps.
struct MilestoneBoard: View {
    let values: MilestoneValues
    let abstinence: [ChallengeItem]
    @State private var ladders: [MilestoneLadder] = MilestoneStore.all()
    @State private var edited: MilestoneLadder?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(ladders) { ladder in
                NavigationLink {
                    MilestoneDetailView(ladder: ladder, value: values.value(of: ladder.kind))
                } label: {
                    ladderCard(ladder)
                }
                .buttonStyle(.plain)
                    .contextMenu {
                        Button { edited = ladder } label: { Label(L("Bearbeiten", "Edit"), systemImage: "pencil") }
                        Button(role: .destructive) {
                            MilestoneStore.remove(ladder.id)
                            ladders = MilestoneStore.all()
                        } label: { Label(L("Löschen", "Delete"), systemImage: "trash") }
                    }
            }
            ForEach(abstinence) { challenge in
                NavigationLink {
                    AbstinenceDetailView(challengeID: challenge.id)
                } label: {
                    abstinenceCard(challenge)
                }
                .buttonStyle(.plain)
            }
            Text(L(
                "Neue Meilensteine über das Plus oben rechts. Jede erreichte Stufe bringt einmalig XP und Coins und bleibt erreicht, auch wenn der Wert später sinkt.",
                "Add milestones with the plus at the top right. Each step reached pays XP and coins once and stays reached, even if the value falls later."
            ))
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .sheet(item: $edited, onDismiss: { ladders = MilestoneStore.all() }) { MilestoneLadderForm(ladder: $0) }
        .onAppear { ladders = MilestoneStore.all() }
    }

    /// One ladder: the current value, the way to the next step, and the steps as chips.
    private func ladderCard(_ ladder: MilestoneLadder) -> some View {
        let value = values.value(of: ladder.kind)
        let reached = MilestoneStore.reached(ladder)
        let next = ladder.thresholds.first { reached[$0] == nil }
        return VStack(alignment: .leading, spacing: 8) {
            Label(ladder.kind.title, systemImage: ladder.kind.symbol).font(.headline)
            if let next {
                ProgressView(value: min(Double(value) / Double(max(next, 1)), 1)).appAccentTint()
                Text("\(MilestoneFormat.value(value, kind: ladder.kind)) / \(MilestoneFormat.value(next, kind: ladder.kind))")
                    .font(.caption).foregroundStyle(.secondary).monospacedDigit()
            } else {
                Text(L("Alle Stufen erreicht", "All steps reached")).font(.caption).foregroundStyle(.secondary)
            }
            stepChips(ladder.thresholds.map { (MilestoneFormat.value($0, kind: ladder.kind), reached[$0] != nil) })
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appGlassCard(radius: 18)
    }

    /// The bonus steps of an abstinence challenge in its running streak.
    private func abstinenceCard(_ challenge: ChallengeItem) -> some View {
        let start = challenge.startDate ?? challenge.createdAt
        let reached = Set(AbstinenceRules.reached(start: start, now: AppClock.now))
        return VStack(alignment: .leading, spacing: 8) {
            Label(challenge.title, systemImage: "hourglass").font(.headline)
            stepChips(AbstinenceMilestone.allCases.map { ($0.label, reached.contains($0)) })
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appGlassCard(radius: 18)
    }

    /// The steps as small capsules, filled when reached.
    private func stepChips(_ steps: [(String, Bool)]) -> some View {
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
struct MilestoneDetailView: View {
    let value: Int
    @State private var ladder: MilestoneLadder
    @State private var editing = false
    @Environment(\.dismiss) private var dismiss

    init(ladder: MilestoneLadder, value: Int) {
        self.value = value
        _ladder = State(initialValue: ladder)
    }

    var body: some View {
        let reached = MilestoneStore.reached(ladder)
        let next = ladder.thresholds.first { reached[$0] == nil }
        AppForm {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(MilestoneFormat.value(value, kind: ladder.kind))
                        .font(.largeTitle.bold())
                        .monospacedDigit()
                    if let next {
                        ProgressView(value: min(Double(value) / Double(max(next, 1)), 1)).appAccentTint()
                        Text(L("Noch \(MilestoneFormat.value(max(next - value, 0), kind: ladder.kind)) bis \(MilestoneFormat.value(next, kind: ladder.kind))",
                               "\(MilestoneFormat.value(max(next - value, 0), kind: ladder.kind)) to go until \(MilestoneFormat.value(next, kind: ladder.kind))"))
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text(L("Alle Stufen erreicht", "All steps reached")).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }
            Section(L("Stufen", "Steps")) {
                ForEach(Array(ladder.thresholds.enumerated()), id: \.element) { index, threshold in
                    HStack {
                        Image(systemName: reached[threshold] != nil ? "checkmark.seal.fill" : "seal")
                            .appAccentForeground()
                        VStack(alignment: .leading, spacing: 2) {
                            Text(MilestoneFormat.value(threshold, kind: ladder.kind)).font(.body.weight(.semibold))
                            Text(reached[threshold].map { L("Erreicht am \(AppDate.numeric($0))", "Reached on \(AppDate.numeric($0))") }
                                 ?? L("Offen", "Open"))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("+\(MilestoneRules.xp(stepIndex: index)) XP · \(MilestoneRules.coins(stepIndex: index)) Coins")
                            .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                    }
                }
            }
            Section {
                Button(L("Meilenstein löschen", "Delete milestone"), role: .destructive) {
                    MilestoneStore.remove(ladder.id)
                    dismiss()
                }
            }
        }
        .navigationTitle(ladder.kind.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button(L("Bearbeiten", "Edit")) { editing = true } }
        .sheet(isPresented: $editing, onDismiss: {
            ladder = MilestoneStore.all().first { $0.id == ladder.id } ?? ladder
        }) { MilestoneLadderForm(ladder: ladder) }
    }
}

/// Edits the steps of a ladder; money in euros.
struct MilestoneLadderForm: View {
    @Environment(\.dismiss) private var dismiss
    @State private var ladder: MilestoneLadder
    @State private var steps: [String]

    init(ladder: MilestoneLadder) {
        _ladder = State(initialValue: ladder)
        _steps = State(initialValue: ladder.thresholds.map { ladder.kind.isMoney ? String($0 / 100) : String($0) })
    }

    var body: some View {
        NavigationStack {
            AppForm {
                Section {
                    ForEach(steps.indices, id: \.self) { index in
                        HStack {
                            TextField(L("Stufe", "Step"), text: $steps[index]).keyboardType(.numberPad)
                            if ladder.kind.isMoney { Text("€").foregroundStyle(.secondary) }
                        }
                    }
                    .onDelete { steps.remove(atOffsets: $0) }
                    Button { steps.append("") } label: { Label(L("Stufe hinzufügen", "Add step"), systemImage: "plus") }
                } header: {
                    Label(ladder.kind.title, systemImage: ladder.kind.symbol)
                }
            }
            .navigationTitle(L("Meilenstein", "Milestone"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("Abbrechen", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Speichern", "Save")) {
                        let values = steps.compactMap { Int($0.filter(\.isNumber)) }.map { ladder.kind.isMoney ? $0 * 100 : $0 }
                        MilestoneStore.save(MilestoneLadder(id: ladder.id, kind: ladder.kind, thresholds: values))
                        dismiss()
                    }
                }
            }
        }
    }
}
