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
                ForEach(CoinLedgerOrder.sorted(transactions)) { transaction in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(transaction.title)
                            Text(AppDate.numeric(transaction.date))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        CoinAmountView(
                            amount: transaction.amount,
                            showsPlus: transaction.amount > 0
                        )
                    }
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
}
