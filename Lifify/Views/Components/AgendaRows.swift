import LififyCore
import SwiftUI

/// Fixed widths of agenda rows, so icons, titles, coins, and streaks line up on every day card.
enum AgendaRowMetrics {
    /// The width of the icon column.
    static let icon: CGFloat = 28
    /// The space between the columns.
    static let spacing: CGFloat = 12
    /// The width kept for the coins.
    static let coins: CGFloat = 56
    /// The width kept for the streak, also when a challenge has none.
    static let streak: CGFloat = 36
}

/// One challenge on a day card: icon, title with an optional caption, coins, and streak, without
/// a check circle. Home and the calendar share it so both look the same.
struct AgendaChallengeRow: View {
    let icon: String
    let title: String
    var caption: String?
    let coins: Int
    /// The running streak, or `nil` when streaks are off for the challenge.
    var streak: Int?

    var body: some View {
        HStack(alignment: .center, spacing: AgendaRowMetrics.spacing) {
            AppSymbolImage(name: icon)
                .frame(width: AgendaRowMetrics.icon, height: AgendaRowMetrics.icon)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let caption {
                    Text(caption)
                        .font(.caption2)
                        .appAccentForeground()
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            CoinAmountView(amount: coins, showsPlus: true)
                .font(.caption)
                .frame(minWidth: AgendaRowMetrics.coins, alignment: .trailing)
            Group {
                if let streak {
                    HStack(spacing: 2) {
                        Image(systemName: "flame.fill")
                        Text("\(streak)").monospacedDigit()
                    }
                    .foregroundStyle(.orange)
                } else {
                    Color.clear
                }
            }
            .font(.caption)
            .frame(width: AgendaRowMetrics.streak, alignment: .trailing)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
