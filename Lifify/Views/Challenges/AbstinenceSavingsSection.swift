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
            case .hours: L("Stunden", "Hours")
            case .days: L("Tage", "Days")
            case .weeks: L("Wochen", "Weeks")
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
                Text(L("Ersparnis anzeigen", "Show savings"))
            }
            if draft.isOn {
                LabeledContent(L("Preis pro Einheit", "Price per unit")) {
                    EuroField(cents: draft.priceCents) { draft.priceCents = $0 }
                }
                TextField(L("Einheit, z. B. Schachtel", "Unit, e.g. pack"), text: $draft.unitName)
                Stepper(value: $draft.lasts, in: 1...365, step: 1) {
                    LabeledContent(L("Reicht für", "Lasts"), value: "\(Int(draft.lasts)) \(draft.span.label)")
                }
                Picker(L("Zeiteinheit", "Time unit"), selection: $draft.span) {
                    ForEach(AbstinenceSavingsDraft.Span.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                if let stored = draft.stored {
                    LabeledContent(L("Entspricht pro Monat", "Equals per month")) {
                        Text(Money.string(cents: stored.perMonth))
                            .monospacedDigit()
                            .foregroundStyle(.green)
                    }
                }
            }
        } header: {
            InfoHeader(L("Ersparnis", "Savings"), info: L(
                "Gib an, was eine Einheit kostet und wie lange sie gereicht hat, etwa eine Schachtel für 8 €, die 2 Tage reicht. Lifify rechnet die abstinente Zeit hoch und zeigt in der Detailansicht, wie viel du in diesem Lauf und insgesamt gespart hast: 10 Tage ohne ergeben dann 40 €. Frühere Läufe zählen mit ihrer Dauer bis zum Rückfall. Das Geld wird nicht gebucht; es ist nur eine Anzeige.",
                "Enter what one unit costs and how long it lasted, such as a pack for 8 € that lasts 2 days. Lifify counts up the clean time and shows in the detail view how much you saved in this run and in total: 10 days without make 40 €. Earlier runs count with their length up to the relapse. The money is not booked; it is only shown."
            ))
        }
        .appGlassRow()
    }
}
