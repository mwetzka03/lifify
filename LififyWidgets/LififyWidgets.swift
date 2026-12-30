import ActivityKit
import AppIntents
import LififyCore
import SwiftUI
import WidgetKit

/// All widgets of the app.
@main
struct LififyWidgetBundle: WidgetBundle {
    var body: some Widget {
        LififyWidget()
        BudgetRingLockWidget()
        NextChallengeLockWidget()
        CoinsLockWidget()
        WorkoutLiveActivity()
        if #available(iOS 18.0, *) {
            StartTrainingControl()
            LogMealControl()
            RemainingBudgetControl()
        }
    }
}

/// One moment of a widget's timeline.
struct LififyEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

/// Shows the stored snapshot and refreshes at midnight, when the day's list changes.
struct LififyProvider: TimelineProvider {
    /// A neutral placeholder.
    func placeholder(in context: Context) -> LififyEntry {
        LififyEntry(date: .now, snapshot: nil)
    }

    /// The current data for the widget gallery.
    func getSnapshot(in context: Context, completion: @escaping (LififyEntry) -> Void) {
        completion(LififyEntry(date: .now, snapshot: WidgetStore.read()))
    }

    /// One entry now and one at the start of tomorrow.
    func getTimeline(in context: Context, completion: @escaping (Timeline<LififyEntry>) -> Void) {
        let snapshot = WidgetStore.read()
        let calendar = Calendar.current
        let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: .now)) ?? .now
        let entries = [LififyEntry(date: .now, snapshot: snapshot), LififyEntry(date: midnight, snapshot: snapshot)]
        let next = calendar.date(byAdding: .day, value: 1, to: midnight) ?? midnight
        completion(Timeline(entries: entries, policy: .after(next)))
    }
}

/// Picks the text in the app's language.
private func text(_ snapshot: WidgetSnapshot?, _ key: String) -> String {
    // The extension has no app settings, so the snapshot carries the app's language.
    Localizer.text("General", key, language: snapshot?.isGerman == false ? "en" : "de")
}

/// Formats cents as euros.
func euros(_ cents: Int) -> String {
    (Double(cents) / 100).formatted(.currency(code: "EUR").locale(Locale(identifier: "de_DE")))
}

/// The accent of the chosen style.
private func accent(_ snapshot: WidgetSnapshot?) -> Color {
    switch snapshot?.paletteRaw {
    case "blue": Color(red: 0.31, green: 0.49, blue: 0.67)
    case "bordeaux": Color(red: 0.537, green: 0.004, blue: 0.020)
    case "violet": Color(red: 0.48, green: 0.38, blue: 0.66)
    case "brass": Color(red: 0.62, green: 0.60, blue: 0.10)
    case "polar": Color(red: 0.04, green: 0.50, blue: 0.48)
    case "sunset": Color(red: 0.80, green: 0.30, blue: 0.22)
    case "aurora": Color(red: 0.62, green: 0.20, blue: 0.68)
    default: Color(red: 0.18, green: 0.62, blue: 0.48)
    }
}

/// Shown instead of amounts while the Finance lock hides them.
private struct LockedAmounts: View {
    let snapshot: WidgetSnapshot?

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "lock.fill").font(.title2)
            Text(text(snapshot, "widget.locked")).font(.caption.weight(.semibold))
        }
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The budget ring with the remaining amount.
private struct BudgetRing: View {
    let finance: WidgetFinance
    let tint: Color

    var body: some View {
        let over = finance.remainingCents < 0
        ZStack {
            Circle().stroke(tint.opacity(0.22), lineWidth: 9)
            Circle()
                .trim(from: 0, to: over ? 1 : finance.usedFraction)
                .stroke(over ? Color.red : tint, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(euros(finance.remainingCents))
                .font(.caption2.bold())
                .foregroundStyle(over ? .red : .primary)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .padding(.horizontal, 12)
        }
    }
}

/// One open challenge, with a check-off button or a link to its training.
private struct ChallengeLine: View {
    let challenge: WidgetChallenge
    let tint: Color

    var body: some View {
        if challenge.canCheckOff {
            Button(intent: WidgetCheckOffIntent(challengeID: challenge.id)) {
                row(symbol: "circle")
            }
            .buttonStyle(.plain)
        } else if let planID = challenge.planID, let url = WidgetRoute.url(plan: planID) {
            Link(destination: url) { row(symbol: "figure.strengthtraining.traditional") }
        } else {
            row(symbol: "lock")
        }
    }

    /// The symbol with the title.
    private func row(symbol: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(tint)
            Text(challenge.title).lineLimit(1)
            Spacer(minLength: 0)
        }
        .font(.caption)
    }
}

/// The day's open challenges.
private struct ChallengeList: View {
    let entry: LififyEntry
    let limit: Int

    var body: some View {
        let items = entry.snapshot?.challenges(on: entry.date) ?? []
        VStack(alignment: .leading, spacing: 5) {
            WidgetHeader(title: text(entry.snapshot, "widget.today"), symbol: "checklist", snapshot: entry.snapshot)
            if items.isEmpty {
                Text(text(entry.snapshot, "widget.allDone")).font(.caption)
            }
            ForEach(items.prefix(limit)) { ChallengeLine(challenge: $0, tint: accent(entry.snapshot)) }
        }
    }
}

/// Applies the widget background.
private extension View {
    /// The system background with a soft wash of the style color from the top corner.
    func widgetSurface(_ snapshot: WidgetSnapshot?) -> some View {
        containerBackground(for: .widget) {
            ZStack {
                Color(uiColor: .secondarySystemBackground)
                LinearGradient(
                    colors: [accent(snapshot).opacity(0.28), accent(snapshot).opacity(0.04)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
    }
}

/// A small heading with a symbol in the style color.
private struct WidgetHeader: View {
    let title: String
    let symbol: String
    let snapshot: WidgetSnapshot?

    var body: some View {
        Label {
            Text(title).foregroundStyle(.secondary)
        } icon: {
            Image(systemName: symbol).foregroundStyle(accent(snapshot))
        }
        .font(.caption.weight(.semibold))
        .lineLimit(1)
    }
}

/// The coins and the longest streak in one line, for the larger widgets' spare room.
private struct CoinsStreakLine: View {
    let snapshot: WidgetSnapshot?

    var body: some View {
        HStack(spacing: 12) {
            Label("\(snapshot?.coins ?? 0)", systemImage: "bitcoinsign.circle.fill")
                .foregroundStyle(snapshot?.isShopLocked == true ? .red : .primary)
            Label("\(snapshot?.longestStreak ?? 0)", systemImage: "flame.fill")
                .foregroundStyle(.orange)
        }
        .font(.caption.weight(.semibold))
        .monospacedDigit()
    }
}

/// The next training with its slot.
private struct TrainingBlock: View {
    let snapshot: WidgetSnapshot?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            WidgetHeader(title: text(snapshot, "widget.nextWorkout"), symbol: "figure.strengthtraining.traditional", snapshot: snapshot)
            if let training = snapshot?.nextTraining {
                Text(training.title).font(.headline).lineLimit(2)
                Text(training.date.formatted(date: .abbreviated, time: .shortened)).font(.caption2).foregroundStyle(.secondary)
            } else {
                Text(text(snapshot, "widget.nothingPlanned")).font(.caption)
            }
        }
    }
}

/// Today's steps with the time they were read, because the widget cannot read Apple Health itself.
private struct StepsLine: View {
    let steps: WidgetSteps
    let snapshot: WidgetSnapshot?

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Label(steps.count.formatted(), systemImage: "figure.walk")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
            Text("\(text(snapshot, "widget.stepsAsOf")) \(steps.readAt.formatted(date: .omitted, time: .shortened))")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}

/// The level with the rank symbol and a thin progress bar.
private struct LevelLine: View {
    let snapshot: WidgetSnapshot?
    var showsBar = true

    var body: some View {
        if let level = snapshot?.level {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Image(systemName: level.rankSymbol).foregroundStyle(accent(snapshot))
                    Text("Lvl \(level.level)").font(.caption.weight(.bold)).monospacedDigit()
                    if showsBar {
                        Text(level.rankTitle).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                .font(.caption)
                if showsBar {
                    ProgressView(value: min(max(level.fraction, 0), 1))
                        .tint(accent(snapshot))
                }
            }
        }
    }
}

/// The budget ring, or the lock while the Finance lock hides amounts.
private struct BudgetOrLock: View {
    let snapshot: WidgetSnapshot?

    var body: some View {
        if let finance = snapshot?.finance {
            BudgetRing(finance: finance, tint: accent(snapshot))
        } else {
            LockedAmounts(snapshot: snapshot)
        }
    }
}

/// The amount per day under the ring, when the budget has one.
private struct DailyLine: View {
    let snapshot: WidgetSnapshot?

    var body: some View {
        if let daily = snapshot?.finance?.dailyCents {
            Text("\(text(snapshot, "widget.perDay")) \(euros(daily))")
                .font(.caption2)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
    }
}

/// The depot value with the change against the day before.
private struct DepotLine: View {
    let finance: WidgetFinance
    let snapshot: WidgetSnapshot?

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "chart.line.uptrend.xyaxis").foregroundStyle(accent(snapshot))
            Text(euros(finance.depotCents)).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
            if let change = finance.depotChangeCents {
                let color: Color = change < 0 ? .red : (change > 0 ? .green : .secondary)
                Text("\(change > 0 ? "+" : "")\(euros(change))")
                    .font(.caption2.bold())
                    .foregroundStyle(color)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(color.opacity(0.15), in: Capsule())
            }
        }
    }
}

/// Small: level and coins on top, the day's budget ring below.
private struct SmallContent: View {
    let entry: LififyEntry

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                LevelLine(snapshot: entry.snapshot, showsBar: false)
                Spacer(minLength: 4)
                Label("\(entry.snapshot?.coins ?? 0)", systemImage: "bitcoinsign.circle.fill")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(entry.snapshot?.isShopLocked == true ? .red : .primary)
                    .lineLimit(1)
            }
            BudgetOrLock(snapshot: entry.snapshot)
            DailyLine(snapshot: entry.snapshot)
        }
    }
}

/// Medium: the budget ring beside the level and today's open challenges.
private struct MediumContent: View {
    let entry: LififyEntry

    var body: some View {
        HStack(spacing: 14) {
            VStack(spacing: 4) {
                BudgetOrLock(snapshot: entry.snapshot)
                DailyLine(snapshot: entry.snapshot)
            }
            .frame(width: 104)
            VStack(alignment: .leading, spacing: 6) {
                LevelLine(snapshot: entry.snapshot)
                ChallengeList(entry: entry, limit: 3)
                Spacer(minLength: 0)
                CoinsStreakLine(snapshot: entry.snapshot)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Large: budget, level, next training, steps, challenges, depot, coins, and streak.
private struct LargeContent: View {
    let entry: LififyEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                VStack(spacing: 4) {
                    BudgetOrLock(snapshot: entry.snapshot)
                    DailyLine(snapshot: entry.snapshot)
                }
                .frame(width: 104, height: 116)
                VStack(alignment: .leading, spacing: 8) {
                    LevelLine(snapshot: entry.snapshot)
                    training
                    if let steps = entry.snapshot?.steps, Calendar.current.isDate(steps.readAt, inSameDayAs: entry.date) {
                        StepsLine(steps: steps, snapshot: entry.snapshot)
                    }
                }
                Spacer(minLength: 0)
            }
            ChallengeList(entry: entry, limit: 6)
            Spacer(minLength: 0)
            HStack {
                if let finance = entry.snapshot?.finance {
                    DepotLine(finance: finance, snapshot: entry.snapshot)
                }
                Spacer(minLength: 8)
                CoinsStreakLine(snapshot: entry.snapshot)
            }
        }
    }

    /// The next training; a tap opens it when it has a plan.
    @ViewBuilder
    private var training: some View {
        if let url = entry.snapshot?.nextTraining?.planID.flatMap(WidgetRoute.url(plan:)) {
            Link(destination: url) { TrainingBlock(snapshot: entry.snapshot) }
        } else {
            TrainingBlock(snapshot: entry.snapshot)
        }
    }
}

/// The one home-screen widget. Each size shows what fits, most important first:
/// small the level, coins, and budget; medium adds today's challenges; large adds the next
/// training, steps, and the depot.
struct LififyWidget: Widget {
    /// Kept from the former overview widget, so a placed large widget stays.
    static let kind = "LififyOverview"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: LififyProvider()) { entry in
            LififyWidgetView(entry: entry)
                .widgetSurface(entry.snapshot)
        }
        .configurationDisplayName("Lifify")
        .description(Localizer.text("General", "widget.gallery.overview"))
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

/// Picks the layout of the widget's size.
private struct LififyWidgetView: View {
    let entry: LififyEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .systemSmall: SmallContent(entry: entry)
        case .systemMedium: MediumContent(entry: entry)
        default: LargeContent(entry: entry)
        }
    }
}

/// The used budget as a round Lock Screen gauge.
struct BudgetRingLockWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LififyBudgetLock", provider: LififyProvider()) { entry in
            Group {
                if let finance = entry.snapshot?.finance {
                    Gauge(value: finance.usedFraction) {
                        Text("%")
                    } currentValueLabel: {
                        Text("\(Int((finance.usedFraction * 100).rounded()))")
                    }
                    .gaugeStyle(.accessoryCircularCapacity)
                } else {
                    Image(systemName: "lock.fill")
                }
            }
            .widgetSurface(entry.snapshot)
        }
        .configurationDisplayName("Budget")
        .description(Localizer.text("General", "widget.gallery.budget"))
        .supportedFamilies([.accessoryCircular])
    }
}

/// The next open challenge on the Lock Screen.
struct NextChallengeLockWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LififyNextLock", provider: LififyProvider()) { entry in
            let items = entry.snapshot?.challenges(on: entry.date) ?? []
            VStack(alignment: .leading, spacing: 1) {
                Text(text(entry.snapshot, "widget.nextChallenge")).font(.caption2)
                Text(items.first?.title ?? text(entry.snapshot, "widget.allDone"))
                    .font(.headline)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .widgetSurface(entry.snapshot)
        }
        .configurationDisplayName(Localizer.text("General", "widget.gallery.nextChallenge"))
        .description(Localizer.text("General", "widget.gallery.nextChallengeDetail"))
        .supportedFamilies([.accessoryRectangular])
    }
}

/// The wallet as one Lock Screen line.
struct CoinsLockWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LififyCoinsLock", provider: LififyProvider()) { entry in
            Text("\(entry.snapshot?.coins ?? 0) Coins")
                .widgetSurface(entry.snapshot)
        }
        .configurationDisplayName("Coins")
        .description(Localizer.text("General", "widget.gallery.coins"))
        .supportedFamilies([.accessoryInline])
    }
}

/// The running training on the Lock Screen and in the Dynamic Island.
struct WorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            let tint = accent(WidgetStore.read())
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(context.attributes.planName).font(.headline.weight(.bold))
                        Spacer()
                        Text(context.attributes.startedAt, style: .timer)
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                    }
                    Text("\(context.state.exercise) · \(context.state.setNumber)/\(context.state.setCount)")
                        .font(.subheadline.weight(.medium))
                    restLine(context.state, tint: tint)
                }
                exercisePicture(context.state, side: 64)
            }
            .padding(14)
            .liveActivityGlassCard()
            .padding(8)
            // A translucent tint lets the Lock Screen show through, so the card reads as glass.
            .activityBackgroundTint(tint.opacity(0.12))
            .activitySystemActionForegroundColor(.primary)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.attributes.planName).font(.caption).lineLimit(1)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.attributes.startedAt, style: .timer).font(.caption).monospacedDigit()
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(context.state.exercise) · \(context.state.setNumber)/\(context.state.setCount)")
                        restLine(context.state, tint: .white)
                    }
                }
            } compactLeading: {
                Image(systemName: "figure.strengthtraining.traditional")
            } compactTrailing: {
                compactTime(context)
            } minimal: {
                Image(systemName: "figure.strengthtraining.traditional")
            }
        }
    }

    /// The picture of the current exercise from the shared folder, if the app left one there.
    @ViewBuilder
    private func exercisePicture(_ state: WorkoutActivityAttributes.ContentState, side: CGFloat) -> some View {
        if let code = state.exerciseCode,
           let url = WorkoutActivityImages.url(for: code),
           let image = UIImage(contentsOfFile: url.path) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(width: side, height: side)
                .background(.white.opacity(0.9), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    /// The rest countdown with a linear bar that runs out, while a rest is running.
    @ViewBuilder
    private func restLine(_ state: WorkoutActivityAttributes.ContentState, tint: Color) -> some View {
        if let end = state.restEndsAt, end > .now {
            VStack(alignment: .leading, spacing: 4) {
                Label {
                    Text(timerInterval: Date.now...end, countsDown: true)
                        .monospacedDigit()
                } icon: {
                    Image(systemName: "timer")
                }
                .font(.caption.weight(.semibold))
                ProgressView(timerInterval: Date.now...end, countsDown: true) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .tint(tint)
            }
        }
    }

    /// The rest time, or the session time without a rest.
    @ViewBuilder
    private func compactTime(_ context: ActivityViewContext<WorkoutActivityAttributes>) -> some View {
        if let end = context.state.restEndsAt, end > .now {
            Text(timerInterval: Date.now...end, countsDown: true).monospacedDigit().frame(width: 44)
        } else {
            Text(context.attributes.startedAt, style: .timer).monospacedDigit().frame(width: 44)
        }
    }
}

/// The inner card of the Live Activity on the Lock Screen: a thin material with a fine outline.
///
/// `glassEffect` is not used here: in a widget extension it drew an empty glass surface on the
/// device and left out the content. The system already draws the Lock Screen background of a
/// Live Activity as glass, so a material card keeps the look and the text stays readable.
private struct LiveActivityGlassCard: ViewModifier {
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        content
            .foregroundStyle(.primary)
            .background(.ultraThinMaterial, in: shape)
            .overlay { shape.strokeBorder(Color.primary.opacity(0.12)) }
    }
}

private extension View {
    /// Draws this content on a glass card inside the Live Activity.
    func liveActivityGlassCard() -> some View {
        modifier(LiveActivityGlassCard())
    }
}
