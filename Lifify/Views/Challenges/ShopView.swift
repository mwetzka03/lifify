import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftData
import SwiftUI

/// Arranges shop tiles in rows.
enum ShopRows {
    /// Splits items into pairs.
    static func pairs<T>(_ items: [T]) -> [[T]] {
        stride(from: 0, to: items.count, by: 2).map { start in
            Array(items[start..<min(start + 2, items.count)])
        }
    }
}

/// Lays out tiles two per row, leaving the second place of an odd last row empty.
struct ShopTileGrid<Item: Identifiable, Tile: View>: View {
    let items: [Item]
    @ViewBuilder let tile: (Item) -> Tile

    var body: some View {
        VStack(spacing: 12) {
            ForEach(Array(ShopRows.pairs(items).enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: 12) {
                    ForEach(row) { tile($0) }
                    if row.count == 1 {
                        Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
    }
}

/// The shop with rewards and streak freezes.
struct ShopView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @Query(sort: \RewardItem.title) private var rewards: [RewardItem]
    @Query(sort: \CoinTransaction.date, order: .reverse) private var transactions: [CoinTransaction]
    @Query private var purchases: [RewardPurchase]
    @Query(sort: \ChallengeItem.title) private var challenges: [ChallengeItem]
    @Query private var completions: [ChallengeCompletion]
    @Query private var calendarEvents: [ChallengeCalendarEvent]
    @AppStorage(StreakSettings.revisionKey) private var streakRevision = 0
    @AppStorage(StreakSettings.freezeFactorKey) private var freezeFactor = 10
    @AppStorage(AppClock.modeKey) private var developerMode = false
    @AppStorage(AppClock.dayKey) private var developerDay = 0.0
    @State private var showingNew = false
    @State private var edited: RewardItem?
    @State private var message: String?
    @State private var timedReward: RewardItem?

    private var activeRewards: [RewardItem] {
        rewards.filter(\.isActive)
    }

    private var streakChallenges: [ChallengeItem] {
        let _ = streakRevision
        return challenges
            .filter { !$0.isArchived && StreakSettings.isEnabled(for: $0.id) }
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    private var balance: Int {
        ChallengeService.walletBalance(transactions: transactions)
    }

    private var isLocked: Bool {
        ShopAccess.isLocked(balance: balance)
    }

    private var lockBanner: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "lock.fill")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.red)
            VStack(alignment: .leading, spacing: 4) {
                Text(ShopCopy.lockedTitle)
                    .font(.headline)
                Text(ShopCopy.lockedMessage(balance: balance))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .appGlassCard(radius: 16)
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(.red.opacity(0.55), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
        .padding(.horizontal, 16)
        .padding(.top, 16)
    }

    var body: some View {
        ScrollView {
            if isLocked {
                lockBanner
            }
            if activeRewards.isEmpty && streakChallenges.isEmpty {
                ContentUnavailableView(Strings.Challenges.theShopIsEmpty, systemImage: "gift")
                    .padding(.top, 48)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    if !streakChallenges.isEmpty {
                        freezeSection
                    }
                    if activeRewards.isEmpty {
                        ContentUnavailableView(Strings.Challenges.noRewards, systemImage: "gift")
                            .padding(.top, 12)
                    } else {
                        Text(Strings.General.rewards)
                            .font(.headline)
                            .padding(.horizontal, 16)
                            .padding(.top, 16)
                        ShopTileGrid(items: activeRewards) { rewardTile($0) }
                            .padding(.horizontal, 16)
                            .padding(.bottom, 16)
                    }
                }
            }
        }
        .appGlassCanvas()
        .navigationTitle(Strings.Challenges.shop)
        .toolbar { Button { showingNew = true } label: { Image(systemName: "plus") } }
        .sheet(isPresented: $showingNew) { RewardForm(reward: nil) }
        .sheet(item: $edited) { RewardForm(reward: $0) }
        .sheet(item: $timedReward) { reward in
            TimedRewardSheet(reward: reward, balance: balance) { minutes in
                message = ChallengeService.purchase(reward: reward, minutes: minutes, transactions: transactions, context: context)
                    ? Strings.Challenges.rewardPurchased
                    : ShopCopy.notEnough
            }
        }
        .alert(Strings.Challenges.shop, isPresented: Binding(
            get: { message != nil },
            set: { if !$0 { message = nil } }
        )) {
            Button("OK") { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    private var freezeSection: some View {
        let _ = freezeFactor
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(Strings.Challenges.streakFreezes, systemImage: "snowflake")
                    .font(.headline)
                Spacer()
                InfoButton(text: Strings.Challenges.aFreezeSavesAChallengeS(StreakSettings.freezeFactor))
            }
            ShopTileGrid(items: streakChallenges) { freezeTile($0) }
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
    }

    /// The icy look of a freeze tile, so it reads as protection, not as a reward.
    private static let freezeGradient = LinearGradient(
        colors: [Color(red: 0.36, green: 0.74, blue: 0.95), Color(red: 0.22, green: 0.45, blue: 0.85)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// One streak freeze offer as a tile: the challenge with its streak and freezes, and the price.
    private func freezeTile(_ challenge: ChallengeItem) -> some View {
        let _ = developerMode
        let _ = developerDay
        let _ = freezeFactor
        let today = AppClock.now
        let freezes = ChallengeService.freezeBalance(for: challenge, completions: completions, events: calendarEvents, on: today)
        let streak = ChallengeService.status(for: challenge, endingOn: today, completions: completions, events: calendarEvents).count
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "snowflake")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(.white.opacity(0.22), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                Text(challenge.title)
                    .appText(.section)
                    .foregroundStyle(.white)
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { Self.freezeGradient }
            HStack(spacing: 10) {
                Label("\(streak)", systemImage: "flame.fill").foregroundStyle(.orange)
                Label("\(freezes)", systemImage: "snowflake").foregroundStyle(Color(red: 0.22, green: 0.55, blue: 0.9))
            }
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .padding(.horizontal, 12)
            .padding(.top, 10)
            Spacer(minLength: 0)
            Button {
                message = ChallengeService.purchaseFreeze(challenge: challenge, transactions: transactions, context: context)
                    ? Strings.Challenges.streakFreezePurchased
                    : ShopCopy.notEnough
            } label: {
                HStack(spacing: 4) {
                    if isLocked { Image(systemName: "lock.fill") }
                    Text(isLocked ? ShopCopy.locked : Strings.General.buyFreeze)
                    CoinAmountView(amount: StreakSettings.price(for: challenge), tint: .white)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, 8)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(isLocked ? AnyShapeStyle(Color.gray) : AnyShapeStyle(Self.freezeGradient), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(isLocked)
            .padding(12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .appGlassCard(radius: 20)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color(red: 0.36, green: 0.74, blue: 0.95).opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [5, 3]))
        }
    }

    /// One reward tile: the coloured head with name and price, what it is, and the buy button.
    private func rewardTile(_ reward: RewardItem) -> some View {
        let accent = rewardAccent(reward)
        return VStack(alignment: .leading, spacing: 0) {
            Button { edited = reward } label: { rewardHead(reward, accent: accent) }
                .buttonStyle(.plain)
            rewardInfo(reward)
            Spacer(minLength: 0)
            rewardBuyButton(reward, accent: accent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .appGlassCard(radius: 20)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(accent.opacity(0.45), lineWidth: 1)
        }
        .contextMenu {
            Button { edited = reward } label: {
                Label(Strings.General.edit, systemImage: "pencil")
            }
            if let url = rewardURL(reward) {
                Button { openURL(url) } label: {
                    Label("Link", systemImage: "safari")
                }
            }
            Button(role: .destructive) {
                deleteReward(reward)
            } label: {
                Label(Strings.General.delete, systemImage: "trash")
            }
        }
    }

    /// Deletes a reward.
    private func deleteReward(_ reward: RewardItem) {
        RewardPolicyStore.remove(for: reward.id)
        context.delete(reward)
        try? context.save()
    }

    /// Returns a reward's link.
    private func rewardURL(_ reward: RewardItem) -> URL? {
        let raw = reward.urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return nil }
        if let url = URL(string: raw), url.scheme != nil { return url }
        return URL(string: "https://\(raw)")
    }

    /// Describes how often a reward was redeemed.
    private func redemptionLabel(_ count: Int) -> String {
        if count == 1 { return Strings.Challenges.redeemedOnce }
        return "\(count)× \(Strings.Challenges.redeemed)"
    }

    /// The abstinence a reward is the exception of, if it is one.
    private func exceptionChallenge(of reward: RewardItem) -> ChallengeItem? {
        AbstinenceSettings.rewardLink(for: reward.id).flatMap { id in challenges.first { $0.id == id } }
    }

    /// The tile's coloured head. An exception names its abstinence under an "Ausnahme" tag, so the
    /// name is never cut after the prefix.
    private func rewardHead(_ reward: RewardItem, accent: Color) -> some View {
        let abstinence = exceptionChallenge(of: reward)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 10) {
                AppSymbolImage(name: reward.icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(.white.opacity(0.22), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    if abstinence != nil {
                        Text(Strings.Challenges.exception.uppercased())
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.white.opacity(0.25), in: Capsule())
                    }
                    Text(abstinence?.title ?? reward.title)
                        .appText(.section)
                        .foregroundStyle(.white)
                        .lineLimit(3)
                        .minimumScaleFactor(0.8)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            rewardPriceLabel(reward)
                .font(.subheadline.weight(.semibold))
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(accent)
    }

    /// The price of a reward; coins per hour when it is bought by time.
    private func rewardPriceLabel(_ reward: RewardItem) -> some View {
        CoinAmountView(amount: reward.price, tint: .white, perHour: TimedRewardStore.curve(for: reward.id) != nil)
    }

    /// What the reward is, how often it was bought, how many exceptions are left, and its link.
    private func rewardInfo(_ reward: RewardItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if !reward.details.isEmpty {
                Text(reward.details)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let left = AbstinenceExceptionLimit.leftText(forReward: reward.id) {
                Label(left.text, systemImage: "hourglass")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(left.isUsedUp ? .red : .primary)
            }
            Text(redemptionLabel(purchases.filter { $0.rewardID == reward.id }.count))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            if let url = rewardURL(reward) {
                Button { openURL(url) } label: {
                    Label(reward.urlString, systemImage: "link")
                        .font(.caption)
                        .appAccentForeground()
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
    }

    /// The buy button; grey with a lock while the shop is locked or the exceptions are used up.
    private func rewardBuyButton(_ reward: RewardItem, accent: Color) -> some View {
        let usedUp = AbstinenceExceptionLimit.remaining(forReward: reward.id) == 0
        return Button {
            if TimedRewardStore.curve(for: reward.id) != nil {
                timedReward = reward
            } else {
                message = ChallengeService.purchase(reward: reward, transactions: transactions, context: context)
                    ? Strings.Challenges.rewardPurchased
                    : ShopCopy.notEnough
            }
        } label: {
            Label {
                Text(isLocked ? ShopCopy.locked : (usedUp ? Strings.Challenges.usedUpForNow : Strings.Challenges.redeem))
            } icon: {
                if isLocked || usedUp { Image(systemName: "lock.fill") }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(isLocked || usedUp ? Color.gray : accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isLocked || usedUp)
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 12)
    }

    /// Returns a reward's accent color.
    private func rewardAccent(_ reward: RewardItem) -> Color {
        let stored = reward.colorHex.trimmingCharacters(in: .whitespacesAndNewlines)
        if !stored.isEmpty, stored.caseInsensitiveCompare("#C78335") != .orderedSame, let custom = color(hex: stored) {
            return custom
        }
        return color(hex: rewardPalette[paletteIndex(reward.id)]) ?? Color(red: 0.78, green: 0.51, blue: 0.21)
    }

    /// Picks a stable palette index.
    private func paletteIndex(_ id: UUID) -> Int {
        var total = 0
        for scalar in id.uuidString.unicodeScalars {
            total = (total + Int(scalar.value)) % rewardPalette.count
        }
        return total
    }

    /// Parses a hex color.
    private func color(hex: String) -> Color? {
        var text = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("#") { text.removeFirst() }
        guard text.count == 6, let value = UInt32(text, radix: 16) else { return nil }
        return Color(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}

private let rewardPalette = [
    "#C45C6A", "#4F7CAC", "#2F9E7A", "#E09A3E", "#7B61A8", "#3D8B8B", "#D4783A", "#5B6EAE"
]
/// Creates or edits a reward.
private struct RewardForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \ChallengeItem.title) private var challenges: [ChallengeItem]
    private let existing: RewardItem?
    @State private var title: String
    @State private var details: String
    @State private var price: Int
    @State private var url: String
    @State private var icon: String
    @State private var colorHex: String
    @State private var allowsMultiple: Bool
    @State private var buysByTime: Bool
    @State private var curve: TimedRewardCurve
    @State private var abstinenceID: UUID?
    @State private var confirmDelete = false

    @MainActor
    init(reward: RewardItem?) {
        existing = reward
        _title = State(initialValue: reward?.title ?? "")
        _details = State(initialValue: reward?.details ?? "")
        _price = State(initialValue: reward?.price ?? 100)
        _url = State(initialValue: reward?.urlString ?? "")
        _icon = State(initialValue: reward?.icon ?? "gift")
        _colorHex = State(initialValue: reward?.colorHex ?? rewardPalette[0])
        _allowsMultiple = State(initialValue: reward.map { RewardPolicyStore.allowsMultiplePurchases(for: $0.id) } ?? true)
        let storedCurve = reward.flatMap { TimedRewardStore.curve(for: $0.id) }
        _buysByTime = State(initialValue: storedCurve != nil)
        _curve = State(initialValue: storedCurve ?? .linear)
        _abstinenceID = State(initialValue: reward.flatMap { AbstinenceSettings.rewardLink(for: $0.id) })
    }

    var body: some View {
        NavigationStack {
            AppForm {
                TextField(Strings.General.title, text: $title)
                TextField(Strings.General.description, text: $details, axis: .vertical)
                Toggle(isOn: $buysByTime) {
                    SettingLabel(title: Strings.Challenges.buyByTime, detail: Strings.Challenges.buyByTimeInfo)
                }
                LabeledContent(buysByTime ? Strings.Challenges.pricePerHour : Strings.Challenges.price) {
                    TextField("0", value: $price, format: .number)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                }
                if buysByTime {
                    Picker(selection: $curve) {
                        Text(Strings.Challenges.priceCurveLinear).tag(TimedRewardCurve.linear)
                        Text(Strings.Challenges.priceCurveDiscount).tag(TimedRewardCurve.discount)
                        Text(Strings.Challenges.priceCurveSurcharge).tag(TimedRewardCurve.surcharge)
                    } label: {
                        SettingLabel(title: Strings.Challenges.priceCurve, detail: Strings.Challenges.priceCurveInfo)
                    }
                }
                Picker(ShopCopy.redemption, selection: $allowsMultiple) {
                    Text(ShopCopy.oneTime).tag(false)
                    Text(ShopCopy.repeatable).tag(true)
                }
                TextField("URL", text: $url).keyboardType(.URL).textInputAutocapitalization(.never)
                Picker(selection: $abstinenceID) {
                    Text(Strings.General.none).tag(Optional<UUID>.none)
                    ForEach(challenges.filter { $0.category == .abstinence && !$0.isArchived }) { challenge in
                        Text(challenge.title).tag(Optional(challenge.id))
                    }
                } label: {
                    SettingLabel(title: Strings.Challenges.abstinenceException, detail: Strings.Challenges.forRewardsLikeOneBeerAt)
                }
                SymbolPicker(title: Strings.General.icon, selection: $icon)
                VStack(alignment: .leading, spacing: 8) {
                    Text(Strings.Challenges.color)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                        ForEach(rewardPalette, id: \.self) { hex in
                            Button {
                                colorHex = hex
                            } label: {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(rewardColor(hex))
                                    .frame(height: 32)
                                    .overlay {
                                        if colorHex.caseInsensitiveCompare(hex) == .orderedSame {
                                            Image(systemName: "checkmark")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(.white)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if existing != nil {
                    Section {
                        Button(Strings.Challenges.deleteReward, role: .destructive) {
                            confirmDelete = true
                        }
                    }
                    .appGlassRow()
                }
            }
            .appGlassList()
            .navigationTitle(Strings.General.reward)
            .confirmationDialog(
                Strings.Challenges.deleteReward2,
                isPresented: $confirmDelete,
                titleVisibility: .visible
            ) {
                Button(Strings.General.delete, role: .destructive) {
                    guard let existing else { return }
                    RewardPolicyStore.remove(for: existing.id)
                    TimedRewardStore.setCurve(nil, for: existing.id)
                    AbstinenceSettings.setRewardLink(nil, for: existing.id)
                    context.delete(existing)
                    try? context.save()
                    dismiss()
                }
                Button(Strings.General.cancel, role: .cancel) {}
            } message: {
                Text(Strings.Challenges.theRewardLeavesTheShopCoins)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Strings.General.cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.General.save2) {
                        guard !title.isEmpty else { return }
                        let reward = existing ?? RewardItem(title: title, price: price)
                        reward.title = title
                        reward.details = details
                        reward.price = max(price, 0)
                        reward.urlString = url
                        reward.icon = icon
                        reward.colorHex = colorHex
                        if existing == nil { context.insert(reward) }
                        RewardPolicyStore.setAllowsMultiplePurchases(allowsMultiple, for: reward.id)
                        TimedRewardStore.setCurve(buysByTime ? curve : nil, for: reward.id)
                        AbstinenceSettings.setRewardLink(abstinenceID, for: reward.id)
                        try? context.save()
                        dismiss()
                    }
                }
            }
        }
    }

    /// Parses a reward's color.
    private func rewardColor(_ hex: String) -> Color {
        var text = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("#") { text.removeFirst() }
        guard text.count == 6, let value = UInt32(text, radix: 16) else {
            return Color(red: 0.78, green: 0.51, blue: 0.21)
        }
        return Color(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}

/// Texts of the shop.
enum ShopCopy {
    static var notEnough: String { Strings.Challenges.notEnoughCoins }
    static var redemption: String { Strings.Challenges.redemption }
    static var oneTime: String { Strings.Challenges.oneTime }
    static var repeatable: String { Strings.Challenges.repeatable }
    static var locked: String { Strings.General.locked }
    static var lockedTitle: String { Strings.Challenges.shopLocked }

    /// Explains the lock and how many coins are missing.
    static func lockedMessage(balance: Int) -> String {
        let missing = ShopAccess.coinsToUnlock(balance: balance)
        return Strings.Challenges.yourBalanceIsCoinsEarnMore(balance, missing)
    }
}
