import LififyCore
import LififyFinance
import LififyChallenges
import LififyHealth
import SwiftUI

/// Shared type scale for every screen except Finance.
enum AppTextRole: String, Equatable, CaseIterable {
    case screenTitle
    case section
    case row
    case caption
    case value
}

/// Shared layout values.
enum AppChrome {
    static let version = AppVersion.current

    /// Screens that use the painted canvas. Finance keeps its own card arrangement.

    /// The font of a text role.
    static func font(_ role: AppTextRole) -> Font {
        switch role {
        case .screenTitle: .title2.weight(.bold)
        case .section: .title3.weight(.bold)
        case .row: .body
        case .caption: .caption
        case .value: .title3.weight(.semibold)
        }
    }
}

/// One tab of the app.
struct AppTab: Equatable {
    var title: String
    var symbol: String
    var tag: Int
}

/// The app's tabs.
enum AppTabs {
    /// Lists the tabs.
    static func items() -> [AppTab] {
        [
            AppTab(title: Strings.General.home, symbol: "house", tag: 0),
            AppTab(title: Strings.General.finance, symbol: "eurosign.circle", tag: 1),
            AppTab(title: Strings.General.achievements, symbol: AppSymbol.achievements, tag: 2),
            AppTab(title: Strings.General.health, symbol: AppSymbol.health, tag: 3),
            AppTab(title: Strings.General.settings, symbol: "gear", tag: 4)
        ]
    }
}

/// The sections of the Health tab.
enum HealthScreen {
    /// Lists the section titles.
    static func sectionTitles() -> [String] {
        [Strings.General.training, Strings.General.nutrition]
    }
}

/// The depot board stays behind the loading card until its snapshot is ready.
/// A later change in the books does not put the card back.
enum DepotLoad {
    static func showsBoard(ready: Bool) -> Bool { ready }

    static func shouldSpin(ready: Bool, opened: Bool) -> Bool {
        opened && !ready
    }
}

/// The plus menu on the challenges page.
enum ChallengeCreateMenu {
    static var challenge: String { Strings.General.challenge }
    static var sport: String { Strings.General.sportChallenge }
    static var other: String { Strings.General.otherChallenge }
    static var milestone: String { Strings.General.milestone }
    /// An abstinence timer, offered as a kind of milestone.
    static var abstinence: String { Strings.General.abstinence }
    /// A milestone with a value the person keeps up to date.
    static var ownMilestone: String { Strings.General.otherMilestone }
    static var group: String { Strings.General.group }
    /// The top level of the plus menu, in its order.
    static var labels: [String] { [challenge, milestone, group] }
}

/// A category with nothing left unpinned is not shown. A workout-locked card has no check circle.
enum ChallengeBoard {
    static func showsCategory(unpinned: Int) -> Bool { unpinned > 0 }
    static func showsCheckCircle(allowsHand: Bool) -> Bool { allowsHand }
}

/// Card layout for Challenges and Health. One challenge in a section uses the full width.
enum CardBoard {
    static let challengeColumnCount = 2
    static let singleCardUsesFullWidth = true
    static let healthFiltersShareOneRow = true
    /// Midpoint of the old capsule (about 28, no extra padding) and the tall one (44 and 6).
    static let toolbarMinHeight: CGFloat = 36
    static let toolbarVerticalPadding: CGFloat = 3

    /// The columns of the challenge grid.
    static func challengeColumns() -> [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: 10, alignment: .top),
            count: challengeColumnCount
        )
    }

    /// A card that is alone in its row uses the full width. Two cards share the row.
    static func spansFullWidth(index: Int, count: Int) -> Bool {
        guard singleCardUsesFullWidth, count > 0, index >= 0, index < count else { return false }
        if count == 1 { return true }
        return count % challengeColumnCount != 0 && index == count - 1
    }

    /// Finds the symbol of a Health title.
    static func healthSymbol(matching title: String) -> String {
        let titles = HealthScreen.sectionTitles()
        if titles.count > 1, title == titles[1] { return "fork.knife" }
        return "dumbbell.fill"
    }
}

/// Texts on challenge cards.
enum ChallengeCardCopy {
    /// Formats minutes.
    static func minutesLabel(_ minutes: Int) -> String {
        Strings.General.minutes(minutes)
    }

    /// Builds the schedule line.
    static func scheduleLine(recurrence: String, minutes: Int?) -> String {
        guard let minutes, minutes > 0 else { return recurrence }
        return "\(recurrence) - \(minutesLabel(minutes))"
    }
}

/// The titles of the account filter.
enum AccountBubbleBar {
    /// Lists the account filter's titles.
    static func titles(accountNames: [String], includesDepot: Bool) -> [String] {
        var titles = [Strings.General.allAccounts]
        titles.append(contentsOf: accountNames)
        if includesDepot { titles.append(Strings.General.portfolio) }
        return titles
    }
}

/// The streak thresholds shown as bubbles.
enum FactorBoard {
    /// Lists the bubble labels.
    static func streakBubbles() -> [String] {
        StreakSettings.thresholds.map { "\($0)×" }
    }
}

/// A selectable bubble. The chosen one shows the style color as text on a light tint of it with an
/// outline, which stays readable in every style and appearance (a full accent fill did not in Violet).
struct ChoiceBubble: View {
    let title: String
    let selected: Bool
    @AppStyle private var style

    var body: some View {
        let fill = style.cardFill
        let accent = style.accent
        Text(title)
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .foregroundStyle(selected ? accent : Color.primary)
            .background {
                // The tint lies over the card fill, so it shows the same on every canvas.
                ZStack {
                    Capsule().fill(fill)
                    Capsule().fill(selected ? accent.opacity(0.22) : Color.clear)
                }
            }
            .overlay { Capsule().strokeBorder(selected ? accent.opacity(0.8) : Color.clear, lineWidth: 1.5) }
    }
}

/// Wraps bubbles onto as many as fit, then shares the leftover width across the gaps in that row.
struct EvenBubbleRow: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offered = proposal.width ?? 0
        let natural = subviews.map { $0.sizeThatFits(.unspecified).width }
        let widest = natural.max() ?? 0
        let width = offered > 0 ? offered : widest
        let lines = lines(in: max(width, 1), subviews: subviews)
        let height = lines.reduce(CGFloat.zero) { $0 + $1.height }
            + lineSpacing * CGFloat(max(lines.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let lines = lines(in: bounds.width, subviews: subviews)
        var y = bounds.minY
        for line in lines {
            let gaps = max(line.indexes.count - 1, 1)
            let extra = line.indexes.count > 1 ? max(bounds.width - line.used, 0) / CGFloat(gaps) : 0
            var x = bounds.minX
            for index in line.indexes {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(
                    at: CGPoint(x: x, y: y),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(width: size.width, height: size.height)
                )
                x += size.width + spacing + extra
            }
            y += line.height + lineSpacing
        }
    }

    /// One line of the flow layout.
    private struct Line {
        var indexes: [Int] = []
        var used: CGFloat = 0
        var height: CGFloat = 0
    }

    /// Breaks the subviews into lines.
    private func lines(in width: CGFloat, subviews: Subviews) -> [Line] {
        var lines: [Line] = []
        var line = Line()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let next = line.indexes.isEmpty ? size.width : line.used + spacing + size.width
            if !line.indexes.isEmpty, next > width + 0.5 {
                lines.append(line)
                line = Line(indexes: [index], used: size.width, height: size.height)
            } else {
                line.indexes.append(index)
                line.used = next
                line.height = max(line.height, size.height)
            }
        }
        if !line.indexes.isEmpty { lines.append(line) }
        return lines
    }
}

/// A toggle row in More.
struct MoreSettingsToggle: View {
    @Binding var isExpanded: Bool

    var body: some View {
        Button {
            withAnimation { isExpanded.toggle() }
        } label: {
            HStack {
                Text(EditorCopy.moreSettings)
                Spacer()
                Image(systemName: "chevron.right")
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
    }
}

/// One entry of the settings list.
struct SettingsDirectoryRow: Identifiable, Equatable {
    var title: String
    var symbol: String
    var id: String { symbol }
}

/// The entries of the settings list.
enum SettingsDirectory {
    /// Lists the entries.
    static func rows() -> [SettingsDirectoryRow] {
        [
            SettingsDirectoryRow(title: Strings.General.userSettings, symbol: "person.fill"),
            SettingsDirectoryRow(title: Strings.General.general, symbol: "gearshape.fill"),
            SettingsDirectoryRow(title: Strings.General.finance, symbol: "eurosign"),
            SettingsDirectoryRow(title: Strings.General.achievements, symbol: AppSymbol.achievements),
            SettingsDirectoryRow(title: Strings.General.health, symbol: AppSymbol.health),
            SettingsDirectoryRow(title: Strings.General.data, symbol: "externaldrive.fill")
        ]
    }
}

/// A row of capsule tabs with a symbol each, the selected one in the style color; used where a screen
/// switches between two or three boards, such as Health and Achievements. It floats above the
/// boards as a control, so from iOS 26 it is Liquid Glass with the selection sliding inside it.
struct CapsuleSwitch: View {
    let items: [(title: String, symbol: String)]
    @Binding var selection: Int
    @AppStyle private var style
    @Namespace private var pill

    var body: some View {
        let accent = style.accent
        HStack(spacing: 4) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                let selected = selection == index
                Button {
                    withAnimation(.snappy) { selection = index }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: item.symbol)
                        Text(item.title)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .foregroundStyle(selected ? accent : Color.primary)
                    .background {
                        if selected {
                            Capsule()
                                .fill(accent.opacity(0.18))
                                .matchedGeometryEffect(id: "pill", in: pill)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .switchSurface(fill: style.cardFill, stroke: style.cardStroke)
    }
}

private extension View {
    /// Real glass from iOS 26; before it, the card fill with its hairline as until now.
    @ViewBuilder
    func switchSurface(fill: Color, stroke: Color) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular.interactive(), in: Capsule())
        } else {
            background(fill, in: Capsule())
                .overlay { Capsule().strokeBorder(stroke, lineWidth: 1) }
        }
    }
}


extension View {
    /// Lets a page switch's pages turn with a sideways swipe: the pages sit in a `TabView` in page
    /// style without dots, which keeps taps and vertical scrolling apart from the swipe.
    func swipePages() -> some View {
        tabViewStyle(.page(indexDisplayMode: .never))
    }
}
