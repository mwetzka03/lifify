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
                    Text(Strings.General.noClearLinkYetEachSide(Insights.minimumDays))
                        .foregroundStyle(.secondary)
                }
                ForEach(insights) { insight in
                    Label(insight.text, systemImage: "lightbulb")
                }
            } else {
                ProgressView()
            }
        } header: {
            InfoHeader(Strings.General.insights, info: Strings.General.lififyComparesDaysWithAndWithout(Insights.windowDays, Insights.minimumDays))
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
