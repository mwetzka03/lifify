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
    /// How the challenge repeats, such as "Weekly · Mon, Wed"; `nil` for a one-time challenge.
    var recurrence: String?
    let coins: Int
    /// The running streak, or `nil` when streaks are off for the challenge.
    var streak: Int?
    /// Whether the challenge is done that day; a done row is faded, so open ones stand out.
    var isDone = false

    var body: some View {
        HStack(alignment: .center, spacing: AgendaRowMetrics.spacing) {
            AppSymbolImage(name: icon)
                .frame(width: AgendaRowMetrics.icon, height: AgendaRowMetrics.icon)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let recurrence {
                    Label(recurrence, systemImage: "repeat")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .labelStyle(.titleAndIcon)
                }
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
        .opacity(isDone ? 0.45 : 1)
        .accessibilityValue(isDone ? L("Erledigt", "Done") : "")
    }
}

/// The daily quests of a day: one tile with a small tile per challenge that repeats every day,
/// shown below the other challenges.
struct DailyQuestTile<Row: View>: View {
    let quests: [ChallengeItem]
    @ViewBuilder let row: (ChallengeItem) -> Row

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(L("Daily Quests", "Daily quests"), systemImage: "sun.max.fill")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            ForEach(quests) { quest in
                row(quest)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .appTintedPlate(radius: 12)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appTintedPlate(radius: 16)
    }
}

/// The inside of a link tile: a title, then a chevron at the right edge. The depot links and the
/// challenge history share it, so every link tile looks the same.
struct LinkTileLabel<Title: View>: View {
    @ViewBuilder let title: Title

    var body: some View {
        HStack {
            title
                .font(.headline)
                .foregroundStyle(.primary)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .contentShape(Rectangle())
    }
}
