import LififyChallenges
import LififyCore
import SwiftUI

/// Asks to confirm the purchase of a reward with a fixed price, in the look of the timed sheet.
struct RewardConfirmSheet: View {
    let reward: RewardItem
    let balance: Int
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss
    @AppStyle private var style

    private var canAfford: Bool { reward.price <= balance }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(reward.title)
                    .font(.headline)
                    .lineLimit(2)
                Spacer()
                CoinAmountView(amount: reward.price)
                    .font(.title3.weight(.semibold))
            }
            buttons
        }
        .padding(20)
        .fittingSheet()
    }

    /// Cancel as a grey plate and confirm in the style color; confirm is grey when the coins do not suffice.
    private var buttons: some View {
        VStack(spacing: 10) {
            Button {
                dismiss()
                onConfirm()
            } label: {
                Text(canAfford
                    ? Strings.Challenges.redeemFor(reward.title, "\(reward.price) \(Strings.Challenges.coins)")
                    : ShopCopy.notEnough)
                    .dialogActionPlate(canAfford ? style.accent : Color.gray)
            }
            .disabled(!canAfford)
            Button { dismiss() } label: {
                Text(Strings.General.cancel)
                    .dialogCancelPlate()
            }
        }
        .buttonStyle(.bouncy)
    }
}
