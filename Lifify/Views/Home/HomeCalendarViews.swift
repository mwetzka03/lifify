import LififyCore
import SwiftUI

/// Moves a drag to a step: a swipe to the left goes forward, to the right backward.
private struct HorizontalSwipeModifier: ViewModifier {
    let onStep: (Int) -> Void

    func body(content: Content) -> some View {
        content.simultaneousGesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    if let step = HomeCalendar.swipeStep(width: value.translation.width, height: value.translation.height) {
                        onStep(step)
                    }
                }
        )
    }
}

extension View {
    /// Calls `onStep(1)` after a swipe to the left and `onStep(-1)` after one to the right.
    func onHorizontalSwipe(_ onStep: @escaping (Int) -> Void) -> some View {
        modifier(HorizontalSwipeModifier(onStep: onStep))
    }
}

/// Swipes the day card in day mode only; other modes leave the card alone.
struct DaySwipe: ViewModifier {
    let isOn: Bool
    let onStep: (Int) -> Void

    func body(content: Content) -> some View {
        if isOn { content.onHorizontalSwipe(onStep) } else { content }
    }
}

/// A small section title with a symbol in the area's color, such as "Budget" or "Calendar".
struct HomeSectionTitle: View {
    let title: String
    let systemImage: String
    let tint: Color

    var body: some View {
        Label {
            Text(title).font(.headline)
        } icon: {
            Image(systemName: systemImage).foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityAddTraits(.isHeader)
    }
}

/// The weekday label of a pill: two letters in capitals, such as "MO".
private func pillWeekday(_ day: Date) -> String {
    String(AppDate.weekdayShort(day).replacingOccurrences(of: ".", with: "").prefix(2)).uppercased()
}

/// The week as seven day pills, Monday to Sunday. The selected pill is filled in the style color
/// and slides to a newly chosen day; a dot marks days with entries. A swipe changes the week.
struct HomeWeekStrip: View {
    let days: [Date]
    @Binding var selected: Date
    let marks: [Date: HomeDayMarks]
    let onSelect: (Date) -> Void
    let onSwipe: (Int) -> Void
    @Namespace private var pill
    @AppStyle private var style

    var body: some View {
        HStack(spacing: 6) {
            ForEach(days, id: \.timeIntervalSinceReferenceDate) { day in
                dayPill(day)
            }
        }
        .padding(8)
        .appGlassCard(radius: 22)
        .onHorizontalSwipe(onSwipe)
    }

    /// One tappable day: weekday, number, and the dot for entries.
    private func dayPill(_ day: Date) -> some View {
        let isSelected = Calendar.current.isDate(day, inSameDayAs: selected)
        let hasEntries = !(marks[Calendar.current.startOfDay(for: day)]?.isEmpty ?? true)
        return Button { onSelect(day) } label: {
            VStack(spacing: 5) {
                Text(pillWeekday(day))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(isSelected ? Color.white.opacity(0.85) : Color.secondary)
                Text(AppDate.day(day))
                    .font(.title3.weight(.bold)).monospacedDigit()
                    .foregroundStyle(isSelected ? Color.white : Color.primary)
                Circle()
                    .fill(isSelected ? Color.white : style.accent)
                    .frame(width: 5, height: 5)
                    .opacity(hasEntries ? 1 : 0)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(style.accent)
                        .matchedGeometryEffect(id: "selection", in: pill)
                } else if AppClock.isToday(day) {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(style.accent, lineWidth: 1.5)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(AppDate.weekdayAndNumeric(day))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// The month as a grid of day tiles, Monday first. Today is outlined, the selected day filled; days
/// with entries carry a filled dot for events and a hollow one for challenges.
struct HomeMonthGrid: View {
    let days: [HomeCalendarDay]
    @Binding var selected: Date
    let marks: [Date: HomeDayMarks]
    let onSelect: (Date) -> Void
    let onSwipe: (Int) -> Void
    @AppStyle private var style

    var body: some View {
        VStack(spacing: 10) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(Array(AppDate.veryShortWeekdaysMondayFirst.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                }
                ForEach(days, id: \.date) { tile($0) }
            }
            legend
        }
        .padding(10)
        .appGlassCard(radius: 22)
        .onHorizontalSwipe(onSwipe)
    }

    /// One day tile.
    private func tile(_ day: HomeCalendarDay) -> some View {
        let isSelected = Calendar.current.isDate(day.date, inSameDayAs: selected)
        let dayMarks = marks[Calendar.current.startOfDay(for: day.date)] ?? HomeDayMarks(hasEvents: false, hasChallenges: false)
        return Button { onSelect(day.date) } label: {
            VStack(spacing: 4) {
                Text(AppDate.day(day.date))
                    .font(.subheadline.weight(isSelected ? .bold : .medium)).monospacedDigit()
                    .foregroundStyle(isSelected ? Color.white : Color.primary)
                HStack(spacing: 3) {
                    if dayMarks.hasEvents {
                        Circle().fill(isSelected ? Color.white : style.accent).frame(width: 5, height: 5)
                    }
                    if dayMarks.hasChallenges {
                        Circle().strokeBorder(isSelected ? Color.white : style.accent, lineWidth: 1.2).frame(width: 5, height: 5)
                    }
                }
                .frame(height: 5)
            }
            .frame(maxWidth: .infinity, minHeight: 46)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? style.accent : style.accent.opacity(0.06))
                if AppClock.isToday(day.date) && !isSelected {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(style.accent, lineWidth: 1.5)
                }
            }
            .opacity(day.isInMonth ? 1 : 0.35)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(AppDate.weekdayAndNumeric(day.date))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// What the dots mean.
    private var legend: some View {
        HStack(spacing: 14) {
            Label(Strings.General.events, systemImage: "circle.fill").foregroundStyle(style.accent)
            Label(Strings.General.challenges, systemImage: "circle").foregroundStyle(style.accent)
            Spacer()
        }
        .font(.caption)
    }
}
