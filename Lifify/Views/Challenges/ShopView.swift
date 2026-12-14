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
                ContentUnavailableView(L("Der Shop ist leer", "The shop is empty"), systemImage: "gift")
                    .padding(.top, 48)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    if !streakChallenges.isEmpty {
                        freezeSection
                    }
                    if activeRewards.isEmpty {
                        ContentUnavailableView(L("Keine Belohnungen", "No rewards"), systemImage: "gift")
                            .padding(.top, 12)
                    } else {
                        Text(L("Belohnungen", "Rewards"))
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
        .navigationTitle(L("Shop", "Shop"))
        .toolbar { Button { showingNew = true } label: { Image(systemName: "plus") } }
        .sheet(isPresented: $showingNew) { RewardForm(reward: nil) }
        .sheet(item: $edited) { RewardForm(reward: $0) }
        .alert(L("Shop", "Shop"), isPresented: Binding(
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
                Label(L("Streak-Freezes", "Streak freezes"), systemImage: "snowflake")
                    .font(.headline)
                Spacer()
                InfoButton(text: L(
                    "Ein Freeze rettet die Streak einer Challenge über einen verpassten Tag. Jede Challenge mit Streaks startet mit zwei Freezes. Ein weiterer kostet das \(StreakSettings.freezeFactor)-Fache ihrer Basis-Coins und gilt nur für diese Challenge. Den Faktor stellst du unter Einstellungen › Erfolge › Belohnungen ein.",
                    "A freeze saves a challenge's streak across a missed day. Each challenge with streaks starts with two freezes. Another one costs \(StreakSettings.freezeFactor) times its base coins and applies only to that challenge. Set the factor under Settings › Achievements › Rewards."
                ))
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
                    ? L("Streak-Freeze gekauft.", "Streak freeze purchased.")
                    : ShopCopy.notEnough
            } label: {
                HStack(spacing: 4) {
                    if isLocked { Image(systemName: "lock.fill") }
                    Text(isLocked ? ShopCopy.locked : L("Freeze kaufen", "Buy freeze"))
                    CoinAmountView(amount: StreakSettings.price(for: challenge), tint: .white)
                }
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

    /// One reward tile.
    private func rewardTile(_ reward: RewardItem) -> some View {
        let accent = rewardAccent(reward)
        return VStack(alignment: .leading, spacing: 0) {
            Button { edited = reward } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .center, spacing: 10) {
                        AppSymbolImage(name: reward.icon)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(.white.opacity(0.22), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        Text(reward.title)
                            .appText(.section)
                            .foregroundStyle(.white)
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    CoinAmountView(amount: reward.price, tint: .white)
                        .font(.subheadline.weight(.semibold))
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(accent)
            }
            .buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 6) {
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
                Text(redemptionLabel(purchases.filter { $0.rewardID == reward.id }.count))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                if let left = AbstinenceExceptionLimit.remaining(forReward: reward.id) {
                    Text(L("Noch \(left) Ausnahme(n) erlaubt", "\(left) exception(s) left"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(left == 0 ? .red : .secondary)
                }
                if !reward.details.isEmpty {
                    Text(reward.details)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            Spacer(minLength: 0)
            let usedUp = AbstinenceExceptionLimit.remaining(forReward: reward.id) == 0
            Button {
                message = ChallengeService.purchase(reward: reward, transactions: transactions, context: context)
                    ? L("Belohnung gekauft.", "Reward purchased.")
                    : ShopCopy.notEnough
            } label: {
                Label {
                    Text(isLocked ? ShopCopy.locked : (usedUp ? L("Für jetzt aufgebraucht", "Used up for now") : L("Einlösen", "Redeem")))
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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .appGlassCard(radius: 20)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(accent.opacity(0.45), lineWidth: 1)
        }
        .contextMenu {
            Button { edited = reward } label: {
                Label(L("Bearbeiten", "Edit"), systemImage: "pencil")
            }
            if let url = rewardURL(reward) {
                Button { openURL(url) } label: {
                    Label("Link", systemImage: "safari")
                }
            }
            Button(role: .destructive) {
                deleteReward(reward)
            } label: {
                Label(L("Löschen", "Delete"), systemImage: "trash")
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
        if count == 1 { return L("1× eingelöst", "Redeemed once") }
        return "\(count)× \(L("eingelöst", "redeemed"))"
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
        _abstinenceID = State(initialValue: reward.flatMap { AbstinenceSettings.rewardLink(for: $0.id) })
    }

    var body: some View {
        NavigationStack {
            AppForm {
                TextField(L("Titel", "Title"), text: $title)
                TextField(L("Beschreibung", "Description"), text: $details, axis: .vertical)
                LabeledContent(L("Preis", "Price")) {
                    TextField("0", value: $price, format: .number)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                }
                Picker(ShopCopy.redemption, selection: $allowsMultiple) {
                    Text(ShopCopy.oneTime).tag(false)
                    Text(ShopCopy.repeatable).tag(true)
                }
                TextField("URL", text: $url).keyboardType(.URL).textInputAutocapitalization(.never)
                Picker(selection: $abstinenceID) {
                    Text(L("Keine", "None")).tag(Optional<UUID>.none)
                    ForEach(challenges.filter { $0.category == .abstinence && !$0.isArchived }) { challenge in
                        Text(challenge.title).tag(Optional(challenge.id))
                    }
                } label: {
                    SettingLabel(title: L("Abstinenz-Ausnahme", "Abstinence exception"), detail: L(
                        "Für Belohnungen wie „ein Bier am Wochenende“: Wird sie eingelöst, läuft der Timer der gewählten Abstinenz weiter, es zählt also nicht als Rückfall. Der Kauf wird unter der Abstinenz als Ausnahme mit Zeitpunkt gespeichert.",
                        "For rewards like \"one beer at the weekend\": redeeming it keeps the chosen abstinence's timer running, so it does not count as a relapse. The purchase is stored on the abstinence as an exception with its time."
                    ))
                }
                SymbolPicker(title: L("Symbol", "Icon"), selection: $icon)
                VStack(alignment: .leading, spacing: 8) {
                    Text(L("Farbe", "Color"))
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
                        Button(L("Belohnung löschen", "Delete reward"), role: .destructive) {
                            confirmDelete = true
                        }
                    }
                    .appGlassRow()
                }
            }
            .appGlassList()
            .navigationTitle(L("Belohnung", "Reward"))
            .confirmationDialog(
                L("Belohnung löschen?", "Delete reward?"),
                isPresented: $confirmDelete,
                titleVisibility: .visible
            ) {
                Button(L("Löschen", "Delete"), role: .destructive) {
                    guard let existing else { return }
                    RewardPolicyStore.remove(for: existing.id)
                    AbstinenceSettings.setRewardLink(nil, for: existing.id)
                    context.delete(existing)
                    try? context.save()
                    dismiss()
                }
                Button(L("Abbrechen", "Cancel"), role: .cancel) {}
            } message: {
                Text(L(
                    "Die Belohnung verschwindet aus dem Shop. Bereits verbrauchte Coins bleiben verbucht.",
                    "The reward leaves the shop. Coins already spent stay on the record."
                ))
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("Abbrechen", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Speichern", "Save")) {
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
    static var notEnough: String { L("Nicht genug Coins.", "Not enough coins.") }
    static var redemption: String { L("Einlösbarkeit", "Redemption") }
    static var oneTime: String { L("Einmalig", "One-time") }
    static var repeatable: String { L("Mehrmals", "Repeatable") }
    static var locked: String { L("Gesperrt", "Locked") }
    static var lockedTitle: String { L("Shop gesperrt", "Shop locked") }

    /// Explains the lock and how many coins are missing.
    static func lockedMessage(balance: Int) -> String {
        let missing = ShopAccess.coinsToUnlock(balance: balance)
        return L(
            "Dein Guthaben liegt bei \(balance) Coins. Mit \(missing) Coins mehr kannst du wieder einkaufen.",
            "Your balance is \(balance) coins. Earn \(missing) more coins to shop again."
        )
    }
}
