import LififyChallenges
import LififyCore
import SwiftUI

/// All walking badges by month, year, and total: earned ones in the style color with their day,
/// open ones grey with the steps still to go.
struct StepBadgeGallery: View {
    var body: some View {
        let earned = StepBadgeStore.earned()
        AppForm {
            ForEach(StepBadgeScope.allCases) { scope in
                Section {
                    ForEach(StepBadges.badges(scope)) { badge in
                        StepBadgeRow(badge: badge, earnedOn: earned[badge.id])
                    }
                } header: {
                    Text(scope.title)
                } footer: {
                    if scope != .total {
                        Text(L("Ein Abzeichen bleibt, auch wenn der Zeitraum neu beginnt.",
                               "A badge stays when the period starts again."))
                    }
                }
                .appGlassRow()
            }
        }
        .appGlassList()
        .navigationTitle(L("Laufabzeichen", "Walking badges"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// One badge with its symbol, name, comparison, distance, and the day it was earned.
struct StepBadgeRow: View {
    let badge: StepBadge
    let earnedOn: Date?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            StepBadgeMedal(badge: badge, earned: earnedOn != nil, side: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(badge.name).font(.body.weight(.semibold))
                Text(badge.detail).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(caption).font(.caption2).foregroundStyle(.secondary).monospacedDigit()
            }
        }
        .opacity(earnedOn == nil ? 0.55 : 1)
        .padding(.vertical, 2)
    }

    /// Steps and distance, and the day once earned.
    private var caption: String {
        let distance = L("\(badge.steps.formatted()) Schritte · ≈ \(badge.kilometres.formatted()) km",
                         "\(badge.steps.formatted()) steps · ≈ \(badge.kilometres.formatted()) km")
        guard let earnedOn else { return distance }
        return distance + " · " + L("seit \(AppDate.numeric(earnedOn))", "since \(AppDate.numeric(earnedOn))")
    }
}

/// A badge's symbol in a round plate, tinted in the style color once earned.
struct StepBadgeMedal: View {
    let badge: StepBadge
    let earned: Bool
    var side: CGFloat = 36

    var body: some View {
        Image(systemName: badge.symbol)
            .font(.system(size: side * 0.45, weight: .semibold))
            .frame(width: side, height: side)
            .foregroundStyle(earned ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
            .background(Circle().fill(.thinMaterial))
            .overlay(Circle().strokeBorder(earned ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary), lineWidth: 1.5))
            .appAccentTint()
    }
}

/// A link to all badges that shows the highest one earned, for Health and the profile.
struct StepBadgeLink: View {
    var body: some View {
        let highest = StepBadgeStore.highest()
        NavigationLink {
            StepBadgeGallery()
        } label: {
            HStack(spacing: 12) {
                if let highest {
                    StepBadgeMedal(badge: highest, earned: true)
                } else {
                    Image(systemName: "shoeprints.fill").frame(width: 36, height: 36).foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("Laufabzeichen", "Walking badges")).font(.caption).foregroundStyle(.secondary)
                    Text(highest?.name ?? L("Noch keins", "None yet")).font(.subheadline.weight(.semibold))
                }
                Spacer()
                Text("\(StepBadgeStore.earned().count)/\(StepBadges.all.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }
}
