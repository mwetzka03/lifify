import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// The coin balance with its bookings.
struct WalletView: View {
    @Query(sort: \CoinTransaction.date, order: .reverse) private var transactions: [CoinTransaction]
    @Query(sort: \RewardPurchase.date, order: .reverse) private var purchases: [RewardPurchase]
    @Query private var challenges: [ChallengeItem]
    @Query private var completions: [ChallengeCompletion]
    @Environment(\.modelContext) private var context
    @AppStyle private var style

    var body: some View {
        List {
            Section {
                LabeledContent {
                    CoinAmountView(amount: ChallengeService.walletBalance(transactions: transactions))
                } label: {
                    Text(Strings.Challenges.balance)
                }
                LabeledContent(
                    Strings.Challenges.earned,
                    value: "\(transactions.filter { $0.amount > 0 }.reduce(0) { $0 + $1.amount })"
                )
                LabeledContent(
                    Strings.Challenges.spent,
                    value: "\(abs(transactions.filter { $0.amount < 0 }.reduce(0) { $0 + $1.amount }))"
                )
                LabeledContent(Strings.Challenges.purchases, value: "\(purchases.count)")
            }
            .appGlassRow()

            Section(Strings.Challenges.transactions) {
                let classifier = CoinBookingClassifier(
                    challenges: challenges,
                    completions: completions,
                    purchaseIDs: Set(purchases.map(\.id))
                )
                ForEach(CoinLedgerOrder.sorted(transactions)) { transaction in
                    transactionRow(transaction, line: classifier.line(for: transaction))
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            if ChallengeService.isRefundable(transaction, purchases: purchases) {
                                Button(role: .destructive) {
                                    ChallengeService.refund(transaction: transaction, context: context)
                                } label: {
                                    Label(Strings.General.delete, systemImage: "trash")
                                }
                            }
                        }
                }
            }
            .appGlassRow()

            Section(Strings.Challenges.purchases) {
                ForEach(purchases) { purchase in
                    LabeledContent {
                        CoinAmountView(amount: purchase.price)
                    } label: {
                        Text(purchase.title)
                    }
                }
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(Strings.Challenges.wallet)
    }

    /// One booking: the kind's symbol in a tinted circle, "Kind: message", the date, and the amount.
    private func transactionRow(_ transaction: CoinTransaction, line: CoinBookingLine) -> some View {
        HStack(spacing: 12) {
            Image(systemName: line.kind.symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(style.accent)
                .frame(width: 32, height: 32)
                .background(style.accent.opacity(0.16), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                (Text("\(line.kind.label): ").fontWeight(.semibold) + Text(line.message))
                    .lineLimit(2)
                Text(AppDate.numeric(transaction.date))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            CoinAmountView(amount: transaction.amount, showsPlus: transaction.amount > 0)
        }
    }
}
