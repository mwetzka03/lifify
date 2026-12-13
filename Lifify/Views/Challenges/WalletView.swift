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
    @AppStyle private var style

    var body: some View {
        List {
            Section {
                LabeledContent {
                    CoinAmountView(amount: ChallengeService.walletBalance(transactions: transactions))
                } label: {
                    Text(L("Guthaben", "Balance"))
                }
                LabeledContent(
                    L("Verdient", "Earned"),
                    value: "\(transactions.filter { $0.amount > 0 }.reduce(0) { $0 + $1.amount })"
                )
                LabeledContent(
                    L("Ausgegeben", "Spent"),
                    value: "\(abs(transactions.filter { $0.amount < 0 }.reduce(0) { $0 + $1.amount }))"
                )
                LabeledContent(L("Käufe", "Purchases"), value: "\(purchases.count)")
            }
            .appGlassRow()

            Section(L("Transaktionen", "Transactions")) {
                let classifier = CoinBookingClassifier(
                    challenges: challenges,
                    completions: completions,
                    purchaseIDs: Set(purchases.map(\.id))
                )
                ForEach(CoinLedgerOrder.sorted(transactions)) { transaction in
                    transactionRow(transaction, line: classifier.line(for: transaction))
                }
            }
            .appGlassRow()

            Section(L("Käufe", "Purchases")) {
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
        .navigationTitle(L("Wallet", "Wallet"))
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
