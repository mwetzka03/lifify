import LififyCore
import LififyChallenges
import SwiftData
import SwiftUI

/// Draws a reward's stored colour pair as a gradient.
extension RewardColor {
    /// The gradient from the start to the end colour.
    var gradient: LinearGradient {
        LinearGradient(colors: [Self.swiftUIColor(start), Self.swiftUIColor(end)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// The start colour, for outlines and accents.
    var accent: Color { Self.swiftUIColor(start) }

    /// A SwiftUI colour from `#RRGGBB`; the former default amber when it cannot be read.
    private static func swiftUIColor(_ hex: String) -> Color {
        guard let rgb = unitComponents(hex) else { return Color(red: 0.78, green: 0.51, blue: 0.21) }
        return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }
}

/// Creates or edits a reward. Its fields follow the challenge form: title, symbol, colour, then the rest.
struct RewardForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    private let existing: RewardItem?
    private let rewardID: UUID
    @State private var title: String
    @State private var details: String
    @State private var price: Int
    @State private var url: String
    @State private var icon: String
    @State private var colorHex: String
    @State private var allowsMultiple: Bool
    @State private var buysByTime: Bool
    @State private var curve: TimedRewardCurve
    @State private var confirmDelete = false

    @MainActor
    init(reward: RewardItem?) {
        existing = reward
        rewardID = reward?.id ?? UUID()
        _title = State(initialValue: reward?.title ?? "")
        _details = State(initialValue: reward?.details ?? "")
        _price = State(initialValue: reward?.price ?? 100)
        _url = State(initialValue: reward?.urlString ?? "")
        _icon = State(initialValue: reward?.icon ?? "gift")
        _colorHex = State(initialValue: reward?.colorHex ?? RewardColor.palette[0].stored)
        _allowsMultiple = State(initialValue: reward.map { RewardPolicyStore.allowsMultiplePurchases(for: $0.id) } ?? true)
        let storedCurve = reward.flatMap { TimedRewardStore.curve(for: $0.id) }
        _buysByTime = State(initialValue: storedCurve != nil)
        _curve = State(initialValue: storedCurve ?? .linear)
    }

    var body: some View {
        NavigationStack {
            AppForm {
                TextField(Strings.General.title, text: $title)
                SymbolPicker(title: Strings.General.icon, selection: $icon)
                colorGrid
                TextField(Strings.General.description, text: $details, axis: .vertical)
                priceFields
                Picker(ShopCopy.redemption, selection: $allowsMultiple) {
                    Text(ShopCopy.oneTime).tag(false)
                    Text(ShopCopy.repeatable).tag(true)
                }
                TextField("URL", text: $url).keyboardType(.URL).textInputAutocapitalization(.never)
                if existing != nil { deleteSection }
            }
            .appGlassList()
            .navigationTitle(Strings.General.reward)
            .confirmationDialog(Strings.Challenges.deleteReward2, isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(Strings.General.delete, role: .destructive) { deleteExisting() }
                Button(Strings.General.cancel, role: .cancel) {}
            } message: {
                Text(Strings.Challenges.theRewardLeavesTheShopCoins)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Strings.General.cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(Strings.General.save2) { save() } }
            }
        }
    }

    /// The buy-by-time switch, the price, and the price curve.
    @ViewBuilder
    private var priceFields: some View {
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
    }

    /// The eight gradients to choose from; the chosen one carries a check mark.
    private var colorGrid: some View {
        let chosen = RewardColor.resolve(colorHex, rewardID: rewardID)
        return VStack(alignment: .leading, spacing: 8) {
            Text(Strings.Challenges.color)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(RewardColor.palette, id: \.stored) { color in
                    Button { colorHex = color.stored } label: {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(color.gradient)
                            .frame(height: 32)
                            .overlay {
                                if chosen == color {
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
    }

    /// The delete button.
    private var deleteSection: some View {
        Section {
            Button(Strings.Challenges.deleteReward, role: .destructive) { confirmDelete = true }
        }
        .appGlassRow()
    }

    /// Deletes the reward with its stored settings and its exception link.
    private func deleteExisting() {
        guard let existing else { return }
        RewardPolicyStore.remove(for: existing.id)
        TimedRewardStore.setCurve(nil, for: existing.id)
        AbstinenceSettings.setRewardLink(nil, for: existing.id)
        context.delete(existing)
        try? context.save()
        dismiss()
    }

    /// Saves the reward. An existing exception link stays as it is; only the abstinence switch changes it.
    private func save() {
        guard !title.isEmpty else { return }
        let reward = existing ?? RewardItem(id: rewardID, title: title, price: price)
        reward.title = title
        reward.details = details
        reward.price = max(price, 0)
        reward.urlString = url
        reward.icon = icon
        reward.colorHex = colorHex
        if existing == nil { context.insert(reward) }
        RewardPolicyStore.setAllowsMultiplePurchases(allowsMultiple, for: reward.id)
        TimedRewardStore.setCurve(buysByTime ? curve : nil, for: reward.id)
        try? context.save()
        dismiss()
    }
}
