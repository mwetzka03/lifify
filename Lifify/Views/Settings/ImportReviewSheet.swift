import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftUI

/// Asks about possible duplicate bookings.
struct ImportReviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var review: ImportReview
    private let onCommit: (ImportReview) -> Void

    init(review: ImportReview, onCommit: @escaping (ImportReview) -> Void) {
        _review = State(initialValue: review)
        self.onCommit = onCommit
    }

    var body: some View {
        NavigationStack {
            List {
                if review.similar.contains(where: \.isExtra) {
                    Section {
                        ForEach($review.similar) { $choice in
                            if choice.isExtra {
                                similarToggle($choice)
                            }
                        }
                    } header: {
                        InfoHeader(Strings.Finance.notBookedYet, info: Strings.Finance.thisDayHasMoreRowsIn)
                    }
                    .appGlassRow()
                }
                if review.similar.contains(where: { !$0.isExtra }) {
                    Section {
                        DisclosureGroup {
                            ForEach($review.similar) { $choice in
                                if !choice.isExtra {
                                    similarToggle($choice)
                                }
                            }
                        } label: {
                            Text(Strings.Finance.similarTransactions)
                        }
                    } header: {
                        InfoHeader(Strings.Finance.probablyBookedAlready, info: Strings.Finance.theseRowsMatchABookingAlready)
                    }
                    .appGlassRow()
                }
            }
            .appGlassList()
            .navigationTitle(Strings.Finance.reviewImport)
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.General.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.General.apply) {
                        onCommit(review)
                        dismiss()
                    }
                }
            }
        }
    }

    /// One question with its switch.
    private func similarToggle(_ choice: Binding<ImportSimilarChoice>) -> some View {
        Toggle(isOn: choice.include) {
            VStack(alignment: .leading, spacing: 4) {
                Text(choice.wrappedValue.title.isEmpty ? Strings.Finance.transaction : choice.wrappedValue.title)
                Text("\(Money.string(cents: choice.wrappedValue.signedAmountCents)) · \(AppDate.numeric(choice.wrappedValue.date))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("\(Strings.Finance.alreadyBooked): \(choice.wrappedValue.existingTitle) · \(AppDate.numeric(choice.wrappedValue.existingDate)) · \(Money.string(cents: choice.wrappedValue.existingAmountCents))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
