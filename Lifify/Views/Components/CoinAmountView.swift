import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftUI

/// A coin amount with its symbol.
struct CoinAmountView: View {
    let amount: Int
    var showsPlus = false
    var tint: Color = .orange
    /// Shows the amount as a price per hour, for rewards bought by time.
    var perHour = false

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "c.circle.fill")
            Text(perHour ? Strings.Challenges.coinsPerHour(amount) : "\(showsPlus && amount > 0 ? "+" : "")\(amount)")
                .monospacedDigit()
                .rollingNumber(amount)
        }
        .foregroundStyle(tint)
    }
}
