import SwiftUI

/// The shared timing of the app's small animations: quick springs that stay out of the way.
enum AppMotion {
    /// A short spring for state changes such as a figure rolling or a row moving.
    static let quick: Animation = .snappy(duration: 0.3)
    /// A slightly bouncier spring for a reward, such as a purchase pulse or a level badge.
    static let celebrate: Animation = .spring(response: 0.4, dampingFraction: 0.6)
    /// The calm fallback when Reduce Motion is on: a short fade, no movement.
    static let reduced: Animation = .easeInOut(duration: 0.15)
}

/// Rolls the digits of a figure when its value changes. With Reduce Motion the figure just changes.
private struct RollingNumberModifier: ViewModifier {
    let value: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .contentTransition(reduceMotion ? .identity : .numericText(value: value))
            .animation(reduceMotion ? nil : AppMotion.quick, value: value)
    }
}

/// Reveals a chart from the left once, on its first appearance; no animation with Reduce Motion.
private struct ChartDrawIn: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn = false

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content
                .mask(alignment: .leading) {
                    GeometryReader { proxy in
                        Rectangle().frame(width: drawn ? proxy.size.width : 0)
                    }
                }
                .onAppear { withAnimation(.easeOut(duration: 0.6)) { drawn = true } }
        }
    }
}

extension View {
    /// Rolls the digits of an amount or counter when `value` changes (use for any shown figure).
    func rollingNumber(_ value: Int) -> some View { modifier(RollingNumberModifier(value: Double(value))) }

    /// Rolls the digits of a decimal figure when `value` changes.
    func rollingNumber(_ value: Double) -> some View { modifier(RollingNumberModifier(value: value)) }

    /// Draws a chart in from the left once, on its first appearance.
    func chartDrawIn() -> some View { modifier(ChartDrawIn()) }
}

/// The check circle of a challenge: it bounces and gives a light haptic when the challenge turns done.
/// Both fire only on a change, never when the view first appears. Reduce Motion keeps the haptic only.
struct CheckCircleSymbol: View {
    let done: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Image(systemName: done ? "checkmark.circle.fill" : "circle")
            .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
            .symbolEffect(.bounce, options: .nonRepeating, value: reduceMotion ? false : done)
            .sensoryFeedback(.impact(weight: .light), trigger: done)
    }
}
