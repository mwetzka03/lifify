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
                        InfoHeader(L("Noch nicht gebucht", "Not booked yet"), info: L(
                            "An diesem Tag hat die Datei mehr Zeilen als das Konto. Übernehmen ist an. Ausschalten lässt die Zeile weg.",
                            "This day has more rows in the file than on the account. Import is on. Turn it off to leave the row out."
                        ))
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
                            Text(L("Ähnliche Buchungen", "Similar transactions"))
                        }
                    } header: {
                        InfoHeader(L("Vermutlich schon gebucht", "Probably booked already"), info: L(
                            "Diese Zeilen gleichen einer Buchung, die schon auf dem Konto steht: gleicher Empfänger, gleicher Betrag, nahes Datum. Sie werden deshalb nicht übernommen. Klappe die Liste auf und schalte eine Zeile ein, wenn sie doch eine eigene Buchung ist.",
                            "These rows match a booking already on the account: same payee, same amount, nearby date, so they are left out. Expand the list and turn a row on if it is a booking of its own after all."
                        ))
                    }
                    .appGlassRow()
                }
            }
            .appGlassList()
            .navigationTitle(L("Import prüfen", "Review import"))
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Abbrechen", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Übernehmen", "Apply")) {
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
                Text(choice.wrappedValue.title.isEmpty ? L("Buchung", "Transaction") : choice.wrappedValue.title)
                Text("\(Money.string(cents: choice.wrappedValue.signedAmountCents)) · \(AppDate.numeric(choice.wrappedValue.date))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("\(L("Vorhanden", "Already booked")): \(choice.wrappedValue.existingTitle) · \(AppDate.numeric(choice.wrappedValue.existingDate)) · \(Money.string(cents: choice.wrappedValue.existingAmountCents))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
