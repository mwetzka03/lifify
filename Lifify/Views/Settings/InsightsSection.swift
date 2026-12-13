import LififyCore
import LififyHealth
import SwiftData
import SwiftUI

/// The insights in the profile: links between areas found in the last 90 days.
struct InsightsSection: View {
    @Environment(\.modelContext) private var context
    let sessions: [WorkoutSession]
    @State private var insights: [Insight]?

    var body: some View {
        Section {
            if let insights {
                if insights.isEmpty {
                    Text(L("Noch kein deutlicher Zusammenhang. Dafür braucht es je Seite mindestens \(Insights.minimumDays) Tage.",
                           "No clear link yet. Each side needs at least \(Insights.minimumDays) days."))
                        .foregroundStyle(.secondary)
                }
                ForEach(insights) { insight in
                    Label(insight.text, systemImage: "lightbulb")
                }
            } else {
                ProgressView()
            }
        } header: {
            InfoHeader(L("Erkenntnisse", "Insights"), info: L("Lifify vergleicht Tage mit und ohne etwas, z. B. Training, wenig Schritte oder Fast Food, mit deinen Ausgaben, deiner Stimmung und Energie, aus deinen Daten der letzten \(Insights.windowDays) Tage. Ein Satz erscheint nur, wenn beide Seiten mindestens \(Insights.minimumDays) Tage haben und der Unterschied deutlich ist. Ein Zusammenhang sagt nichts über die Ursache und ist kein medizinischer Rat.",
                   "Lifify compares days with and without something, such as training, few steps, or fast food, against your spending, mood, and energy, from your data of the last \(Insights.windowDays) days. A sentence appears only when both sides have at least \(Insights.minimumDays) days and the difference is clear. A link says nothing about cause and is no medical advice."))
        }
        .appGlassRow()
        .task { await load() }
    }

    /// Reads the steps, then finds the links.
    private func load() async {
        let steps = await AppleHealthSync.summary(days: Insights.windowDays + 1)?.steps ?? []
        insights = Insights.find(InsightSources.days(context: context, sessions: sessions, steps: steps))
    }
}
