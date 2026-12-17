import LififyChallenges
import LififyCore
import SwiftUI

/// A short celebration when a level is reached: a symbol and "Level N" spring in, then fade out
/// after about a second and a half. It never blocks touches. With Reduce Motion it only fades.
struct LevelUpOverlay: View {
    @State private var celebration = LevelCelebration.shared
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStyle private var style

    var body: some View {
        ZStack {
            if let level = celebration.level {
                badge(level: level)
                    .scaleEffect(shown || reduceMotion ? 1 : 0.4)
                    .opacity(shown ? 1 : 0)
                    .task(id: level) { await play() }
            }
        }
        .allowsHitTesting(false)
        .sensoryFeedback(.success, trigger: celebration.level)
    }

    /// The symbol of the rank with the level in a rounded card.
    private func badge(level: Int) -> some View {
        let rank = ExperienceRank.of(level: level)
        return VStack(spacing: 8) {
            Image(systemName: rank.symbol)
                .font(.system(size: 54))
                .foregroundStyle(rank.color)
            Text("Level \(level)")
                .font(.title.bold())
                .monospacedDigit()
        }
        .padding(.horizontal, 36)
        .padding(.vertical, 24)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(style.accent.opacity(0.5), lineWidth: 1.5) }
        .accessibilityElement(children: .combine)
    }

    /// Springs the badge in, holds it, fades it out, and clears the celebration.
    private func play() async {
        shown = false
        withAnimation(reduceMotion ? AppMotion.reduced : AppMotion.celebrate) { shown = true }
        try? await Task.sleep(for: .milliseconds(1500))
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: 0.3)) { shown = false }
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled else { return }
        celebration.dismiss()
    }
}
