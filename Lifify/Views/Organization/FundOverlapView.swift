import LififyCore
import LififyFinance
import SwiftUI

/// How far the depot's funds hold the same companies, as tiles of pairs with the largest overlap
/// first. A tile opens to the companies both funds hold, with their weight in each fund.
struct FundOverlapView: View {
    let funds: [(name: String, constituents: [FundConstituent])]

    var body: some View {
        let pairs = FundOverlap.pairs(funds)
        let shown = pairs.filter { $0.overlap >= 0.01 }
        List {
            Section {
                ForEach(shown) { pair in
                    FundOverlapTile(pair: pair, shared: shared(pair))
                }
                if shown.isEmpty {
                    Text(Strings.Finance.yourFundsHardlyHoldTheSame)
                        .foregroundStyle(.secondary)
                }
            } header: {
                InfoHeader(Strings.Finance.whichEtfsBuyTheSame, info: info(hidden: pairs.count - shown.count))
            }
            .appGlassRow()
        }
        .appGlassList()
        .navigationTitle(Strings.Finance.overlap)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The companies both funds of a pair hold.
    private func shared(_ pair: FundOverlapPair) -> [SharedCompany] {
        let first = funds.first { $0.name == pair.first }?.constituents ?? []
        let second = funds.first { $0.name == pair.second }?.constituents ?? []
        return FundOverlap.sharedCompanies(first, second)
    }

    /// How the figure is calculated, and the pairs left out.
    private func info(hidden: Int) -> String {
        var text = Strings.Finance.forEachPairLififyAddsUp
        if hidden > 0 {
            text += " " + Strings.Finance.pairsWithoutOverlapAreHidden(hidden)
        }
        return text
    }
}

/// One pair of funds that folds open to the companies they share.
private struct FundOverlapTile: View {
    let pair: FundOverlapPair
    let shared: [SharedCompany]
    @AppStyle private var style
    @State private var isExpanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            companyHeader
            ForEach(shared) { companyRow($0) }
        } label: {
            summary
        }
        .tint(style.accent)
    }

    /// The two funds, a bar, and the overlap in words.
    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            fundLine(1, pair.first)
            fundLine(2, pair.second)
            HStack(spacing: 8) {
                ProgressView(value: min(pair.overlap, 1))
                    .tint(style.accent)
                Text(OverlapFormat.percent(pair.overlap))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .frame(width: 44, alignment: .trailing)
            }
            Text(levelText(pair.level))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .foregroundStyle(.primary)
        .padding(.vertical, 2)
    }

    /// A fund's name with its number, which titles its weight column.
    private func fundLine(_ number: Int, _ name: String) -> some View {
        HStack(spacing: 6) {
            Text("\(number)")
                .font(.caption2.weight(.bold))
                .foregroundStyle(style.accent)
                .frame(width: 18, height: 18)
                .background(style.accent.opacity(0.16), in: Circle())
            Text(name).font(.subheadline.weight(number == 1 ? .semibold : .regular)).lineLimit(1)
        }
    }

    /// The column titles over the companies: one per fund, by its number.
    private var companyHeader: some View {
        HStack {
            Text(Strings.Finance.sharedCompanies(shared.count))
            Spacer()
            Text("ETF 1").frame(width: 64, alignment: .trailing)
            Text("ETF 2").frame(width: 64, alignment: .trailing)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }

    /// One shared company with its weight in each fund.
    private func companyRow(_ company: SharedCompany) -> some View {
        HStack {
            Text(company.name).lineLimit(1)
            Spacer()
            Text(OverlapFormat.weight(company.firstWeight)).frame(width: 64, alignment: .trailing)
            Text(OverlapFormat.weight(company.secondWeight)).frame(width: 64, alignment: .trailing)
        }
        .font(.subheadline.monospacedDigit())
    }

    /// What an overlap level means for the depot.
    private func levelText(_ level: FundOverlapPair.Level) -> String {
        switch level {
        case .strong: Strings.Finance.strongTheTwoMostlyBuyThe
        case .medium: Strings.Finance.mediumANoticeableSharedPart
        case .low: Strings.Finance.lowTheyComplementEachOther
        }
    }
}

/// Number formats of the overlap screen.
private enum OverlapFormat {
    /// A whole percent, for the pair's overlap.
    static func percent(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(0)))
    }

    /// A weight with two decimals, since single companies often hold well under one percent.
    static func weight(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(2)))
    }
}
