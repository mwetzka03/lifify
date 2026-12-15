import LififyChallenges
import LififyCore
import SwiftUI

/// Asks for the time of a reward bought by time: a slider with the live coin cost and the confirm button.
struct TimedRewardSheet: View {
    let reward: RewardItem
    let balance: Int
    let onConfirm: (Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @AppStyle private var style
    @State private var stepIndex: Int

    /// Starts on 60 minutes, or the nearest step when the list has no such step.
    init(reward: RewardItem, balance: Int, onConfirm: @escaping (Int) -> Void) {
        self.reward = reward
        self.balance = balance
        self.onConfirm = onConfirm
        let steps = TimedRewardPricing.steps
        _stepIndex = State(initialValue: steps.firstIndex(of: 60) ?? steps.count / 2)
    }

    private var minutes: Int { TimedRewardPricing.steps[stepIndex] }
    private var cost: Int { ChallengeService.rewardPrice(reward, minutes: minutes) }
    private var canAfford: Bool { cost <= balance }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(Strings.Challenges.chooseTime)
                .font(.headline)
            HStack {
                Text(ChallengeTimeRules.durationText(minutes))
                    .font(.title2.weight(.semibold))
                Spacer()
                CoinAmountView(amount: cost)
                    .font(.title3.weight(.semibold))
            }
            Slider(
                value: Binding(get: { Double(stepIndex) }, set: { stepIndex = Int($0.rounded()) }),
                in: 0...Double(TimedRewardPricing.steps.count - 1),
                step: 1
            )
            .tint(style.accent)
            buttons
        }
        .padding(20)
        .frame(maxHeight: .infinity, alignment: .top)
        .presentationDetents([.medium])
    }

    /// Cancel as a grey plate and confirm in the style color; confirm is grey when the coins do not suffice.
    private var buttons: some View {
        VStack(spacing: 10) {
            Button {
                dismiss()
                onConfirm(minutes)
            } label: {
                Text(canAfford
                    ? Strings.Challenges.redeemFor(reward.title, ChallengeTimeRules.durationText(minutes))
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
