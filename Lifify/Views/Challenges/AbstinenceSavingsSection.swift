import LififyCore
import LififyChallenges
import SwiftUI

/// The editable savings setting of an abstinence form: off, or a price per unit and how long a unit
/// lasted.
struct AbstinenceSavingsDraft: Equatable {
    /// The unit of the "lasts" value.
    enum Span: String, CaseIterable, Identifiable {
        case hours, days, weeks

        var id: String { rawValue }
        var hours: Double {
            switch self {
            case .hours: 1
            case .days: 24
            case .weeks: 168
            }
        }
        var label: String {
            switch self {
            case .hours: Strings.Challenges.hours
            case .days: Strings.General.days
            case .weeks: Strings.General.weeks
            }
        }
    }

    var isOn = false
    var priceCents: Int?
    var unitName = ""
    var lasts: Double = 1
    var span: Span = .days

    /// The draft of a stored setting, or an empty one that is off.
    init(_ savings: AbstinenceSavings? = nil) {
        guard let savings else { return }
        isOn = true
        priceCents = savings.priceCents
        unitName = savings.unitName
        span = [.weeks, .days, .hours].first { savings.lastsHours.truncatingRemainder(dividingBy: $0.hours) == 0 } ?? .hours
        lasts = savings.lastsHours / span.hours
    }

    /// The setting to store, nil when it is off or incomplete.
    var stored: AbstinenceSavings? {
        guard isOn, let priceCents, priceCents > 0, lasts > 0 else { return nil }
        return AbstinenceSavings(
            priceCents: priceCents,
            unitName: unitName.trimmingCharacters(in: .whitespaces),
            lastsHours: lasts * span.hours
        )
    }
}

/// The form section that turns savings on and asks what a unit costs and how long it lasted.
struct AbstinenceSavingsSection: View {
    @Binding var draft: AbstinenceSavingsDraft

    var body: some View {
        Section {
            Toggle(isOn: $draft.isOn.animation()) {
                Text(Strings.Challenges.showSavings)
            }
            if draft.isOn {
                LabeledContent(Strings.Challenges.pricePerUnit) {
                    EuroField(cents: draft.priceCents) { draft.priceCents = $0 }
                }
                TextField(Strings.Challenges.unitEGPack, text: $draft.unitName)
                Stepper(value: $draft.lasts, in: 1...365, step: 1) {
                    LabeledContent(Strings.Challenges.lasts, value: "\(Int(draft.lasts)) \(draft.span.label)")
                }
                Picker(Strings.Challenges.timeUnit, selection: $draft.span) {
                    ForEach(AbstinenceSavingsDraft.Span.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                if let stored = draft.stored {
                    LabeledContent(Strings.Challenges.equalsPerMonth) {
                        Text(Money.string(cents: stored.perMonth))
                            .monospacedDigit()
                            .foregroundStyle(.green)
                    }
                }
            }
        } header: {
            InfoHeader(Strings.Challenges.savings, info: Strings.Challenges.enterWhatOneUnitCostsAnd)
        }
        .appGlassRow()
    }
}
