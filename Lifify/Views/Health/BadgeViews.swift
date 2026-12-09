import LififyChallenges
import LififyCore
import SwiftUI

/// A family of badges as the views need it: a title, its sections, the earned ones, and the
/// caption under a badge.
@MainActor
struct BadgeFamily {
    /// One titled group of badges, such as the month's walking badges.
    struct Group: Identifiable {
        let id: String
        let title: String
        let footer: String?
        let badges: [any AchievementBadge]
    }

    let title: String
    let emptySymbol: String
    let groups: [Group]
    let earned: @MainActor () -> [String: Date]
    let highest: @MainActor () -> (any AchievementBadge)?
    let caption: (any AchievementBadge) -> String

    /// The walking badges by month, year, and total.
    static var walking: BadgeFamily { BadgeFamily(
        title: L("Laufabzeichen", "Walking badges"),
        emptySymbol: "shoeprints.fill",
        groups: StepBadgeScope.allCases.map { scope in
            Group(
                id: scope.rawValue,
                title: scope.title,
                footer: scope == .total ? nil : L("Ein Abzeichen bleibt, auch wenn der Zeitraum neu beginnt.", "A badge stays when the period starts again."),
                badges: StepBadges.badges(scope)
            )
        },
        earned: { StepBadgeStore.earned() },
        highest: { StepBadgeStore.highest() },
        caption: { badge in
            let steps = badge.threshold
            let kilometres = Int((Double(steps) * StepBadges.metresPerStep / 1_000).rounded())
            return L("\(steps.formatted()) Schritte · ≈ \(kilometres.formatted()) km", "\(steps.formatted()) steps · ≈ \(kilometres.formatted()) km")
        }
    ) }

    /// The depot badges, from a used small car to a million.
    static var depot: BadgeFamily { BadgeFamily(
        title: L("Depotabzeichen", "Depot badges"),
        emptySymbol: "chart.line.uptrend.xyaxis",
        groups: [Group(
            id: "depot",
            title: L("Depotwert", "Portfolio value"),
            footer: L("Preise sind grobe Richtwerte. Ein Abzeichen bleibt, auch wenn der Depotwert wieder fällt.",
                      "Prices are rough guide values. A badge stays when the value falls again."),
            badges: DepotBadges.all
        )],
        earned: { DepotBadges.earned() },
        highest: { DepotBadges.highest() },
        caption: { MilestoneFormat.value($0.threshold, kind: .depotValue) }
    ) }
}

/// All badges of a family: earned ones in the style color with their day, open ones grey.
struct BadgeGallery: View {
    let family: BadgeFamily

    var body: some View {
        let earned = family.earned()
        AppForm {
            ForEach(family.groups) { group in
                Section {
                    // Indices, because a key path on an existential badge crashes the compiler.
                    ForEach(group.badges.indices, id: \.self) { index in
                        let badge = group.badges[index]
                        BadgeRow(badge: badge, caption: family.caption(badge), earnedOn: earned[badge.id])
                    }
                } header: {
                    Text(group.title)
                } footer: {
                    if let footer = group.footer { Text(footer) }
                }
                .appGlassRow()
            }
        }
        .appGlassList()
        .navigationTitle(family.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// One badge with its medal, name, comparison, caption, and the day it was earned.
struct BadgeRow: View {
    let badge: any AchievementBadge
    let caption: String
    let earnedOn: Date?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            BadgeMedal(symbol: badge.symbol, earned: earnedOn != nil, side: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(badge.name).font(.body.weight(.semibold))
                Text(badge.detail).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(fullCaption).font(.caption2).foregroundStyle(.secondary).monospacedDigit()
            }
        }
        .opacity(earnedOn == nil ? 0.55 : 1)
        .padding(.vertical, 2)
    }

    /// The caption, and the day once earned.
    private var fullCaption: String {
        guard let earnedOn else { return caption }
        return caption + " · " + L("seit \(AppDate.numeric(earnedOn))", "since \(AppDate.numeric(earnedOn))")
    }
}

/// A badge's symbol on a round medal: filled in the style color once earned, an outline before.
struct BadgeMedal: View {
    let symbol: String
    let earned: Bool
    var side: CGFloat = 36

    var body: some View {
        ZStack {
            if earned {
                Circle().fill(.tint)
                Circle().fill(LinearGradient(colors: [.white.opacity(0.3), .clear], startPoint: .top, endPoint: .bottom))
                Circle().strokeBorder(.white.opacity(0.35), lineWidth: side * 0.06).padding(side * 0.08)
            } else {
                Circle().fill(.thinMaterial)
                Circle().strokeBorder(.quaternary, lineWidth: 1.5)
            }
            Image(systemName: symbol)
                .font(.system(size: side * 0.42, weight: .semibold))
                .foregroundStyle(earned ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
        }
        .frame(width: side, height: side)
        .appAccentTint()
    }
}

/// A link to a family's badges that shows the highest one earned and how many there are.
struct BadgeLink: View {
    let family: BadgeFamily

    var body: some View {
        let highest = family.highest()
        NavigationLink {
            BadgeGallery(family: family)
        } label: {
            HStack(spacing: 12) {
                BadgeMedal(symbol: highest?.symbol ?? family.emptySymbol, earned: highest != nil)
                VStack(alignment: .leading, spacing: 2) {
                    Text(family.title).font(.caption).foregroundStyle(.secondary)
                    Text(highest?.name ?? L("Noch keins", "None yet")).font(.subheadline.weight(.semibold))
                }
                Spacer()
                Text("\(family.earned().count)/\(family.groups.reduce(0) { $0 + $1.badges.count })")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }
}
