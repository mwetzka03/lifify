import LififyCore
import LififyFinance
import SwiftUI

/// How far the depot's funds hold the same companies, as a matrix of percentages.
struct FundOverlapView: View {
    let funds: [(name: String, constituents: [FundConstituent])]
    @Environment(\.colorScheme) private var scheme
    @AppStorage(AppPalette.storageKey) private var paletteRaw = AppPalette.green.rawValue

    /// The style color, so the matrix does not fall back to system blue.
    private var accent: Color {
        AppLook.accent(AppAppearance(scheme), palette: AppPalette.resolved(paletteRaw)).color()
    }

    var body: some View {
        let matrix = FundOverlap.matrix(funds.map(\.constituents))
        List {
            Section {
                ScrollView(.horizontal) {
                    grid(matrix)
                        .padding(.vertical, 8)
                }
            } footer: {
                Text(L(
                    "Je Paar die Summe des kleineren Gewichts jeder Firma, die beide Fonds halten. 100 % heißt: gleiche Firmen mit gleichen Gewichten.",
                    "For each pair, the sum of the smaller weight of every company both funds hold. 100 % means the same companies in the same weights."
                ))
            }
            .appGlassRow()
            Section(L("Fonds", "Funds")) {
                ForEach(Array(funds.enumerated()), id: \.offset) { index, fund in
                    LabeledContent("\(index + 1)", value: fund.name)
                }
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(L("Überschneidung", "Overlap"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The matrix with numbered rows and columns; the funds are listed below by number.
    private func grid(_ matrix: [[Double]]) -> some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            GridRow {
                Text("")
                ForEach(funds.indices, id: \.self) { Text("\($0 + 1)").font(.caption.weight(.semibold)) }
            }
            ForEach(funds.indices, id: \.self) { row in
                GridRow {
                    Text("\(row + 1)").font(.caption.weight(.semibold))
                    ForEach(funds.indices, id: \.self) { column in
                        cell(matrix[row][column], isDiagonal: row == column)
                    }
                }
            }
        }
    }

    /// One overlap, shaded in the style color by its size.
    private func cell(_ value: Double, isDiagonal: Bool) -> some View {
        Text(isDiagonal ? "–" : value.formatted(.percent.precision(.fractionLength(0))))
            .font(.caption.monospacedDigit())
            .frame(width: 52, height: 36)
            .background(accent.opacity(isDiagonal ? 0.05 : 0.1 + 0.7 * value), in: RoundedRectangle(cornerRadius: 6))
    }
}

