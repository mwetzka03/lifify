import LififyChallenges
import LififyCore
import SwiftUI

/// A tapped challenge waiting for the person to confirm the check-off (or taking it back). A new
/// check-off can move to another day in the card; the preview and the day's state follow the day.
struct CheckOffRequest: Identifiable {
    let id = UUID()
    let challenge: ChallengeItem
    private(set) var date: Date
    private(set) var preview: CheckOffPreview
    private(set) var dayChoice: CheckOffDayChoice
    /// Whether the card offers a day choice: only for a new check-off by hand.
    let canChooseDay: Bool
    private let resolve: @MainActor (Date) -> (CheckOffPreview, CheckOffDayChoice)

    /// Builds the request for a tap and works out its preview.
    ///
    /// - Parameters:
    ///   - challenge: The tapped challenge.
    ///   - date: The day of the tap.
    ///   - completions: All check-offs.
    ///   - transactions: The wallet, for the coins a check-off booked.
    ///   - events: The calendar events, for streak goals and coins.
    @MainActor
    static func make(
        challenge: ChallengeItem,
        on date: Date,
        completions: [ChallengeCompletion],
        transactions: [CoinTransaction],
        events: [ChallengeCalendarEvent]
    ) -> CheckOffRequest {
        let resolve: @MainActor (Date) -> (CheckOffPreview, CheckOffDayChoice) = { day in
            (
                ChallengeFinish.preview(challenge: challenge, on: day, completions: completions, transactions: transactions, events: events),
                ChallengeFinish.dayChoice(challenge: challenge, on: day, completions: completions)
            )
        }
        let first = resolve(date)
        let byHand = !challenge.isReadOnly && challenge.category != .abstinence && ChallengeCheckoff.allowsHand(
            category: challenge.category,
            linkedWorkouts: WorkoutLinkStore.planIDs(forChallenge: challenge.id).count,
            followsNutrition: ChallengeCheckoff.isAutomatic(challenge.externalIdentifier)
        )
        return CheckOffRequest(
            challenge: challenge, date: date, preview: first.0, dayChoice: .free,
            canChooseDay: byHand && !first.0.isUndo, resolve: resolve
        )
    }

    /// Moves the check-off to another day and works out its preview again.
    @MainActor
    mutating func choose(day: Date) {
        let result = resolve(day)
        date = day
        preview = result.0
        dayChoice = result.1
    }

    /// Whether the card may book on the chosen day.
    var canConfirm: Bool { dayChoice == .free }

    /// "Check off “GYM”?" or, on another day, with its date; "Take back …?" for an undo.
    var title: String {
        let isToday = Calendar.current.isDate(date, inSameDayAs: AppClock.now)
        if preview.isUndo {
            return Strings.Challenges.takeBackCheckOff(challenge.title)
        }
        return isToday
            ? Strings.Challenges.checkOffQuestion(challenge.title)
            : Strings.Challenges.checkOffQuestionOnDay(challenge.title, AppDate.numeric(date))
    }

    /// The coins and XP, and the streak move when there is one.
    var message: String {
        var lines = [preview.isUndo
            ? Strings.Challenges.checkOffLoses(preview.coins, preview.xp)
            : Strings.Challenges.checkOffBrings(preview.coins, preview.xp)]
        if preview.changesStreak, let before = preview.streakBefore, let after = preview.streakAfter {
            lines.append(Strings.Challenges.streakMoves(before, after))
        }
        return lines.joined(separator: "\n")
    }
}

/// Asks before a check-off is booked: a small card over the screen with what it brings. "Check off"
/// is filled in the style color and "Cancel" is a grey plate, so the two never look alike; taking a
/// check-off back is red.
struct CheckOffConfirmationModifier: ViewModifier {
    @Binding var request: CheckOffRequest?
    let onConfirm: (CheckOffRequest) -> Void

    func body(content: Content) -> some View {
        content.overlay {
            if let pending = request {
                ZStack {
                    Color.black.opacity(0.28)
                        .ignoresSafeArea()
                        .onTapGesture { close() }
                    CheckOffCard(request: pending, onChooseDay: { request?.choose(day: $0) }, onCancel: close) {
                        close()
                        onConfirm(pending)
                    }
                    .padding(.horizontal, 32)
                    .transition(.scale(scale: 0.92).combined(with: .opacity))
                }
            }
        }
        .animation(.snappy(duration: 0.22), value: request?.id)
    }

    private func close() {
        request = nil
    }
}

/// The card of the check-off question: title, coins and XP, streak step, and the two buttons.
private struct CheckOffCard: View {
    let request: CheckOffRequest
    let onChooseDay: (Date) -> Void
    let onCancel: () -> Void
    let onConfirm: () -> Void
    @AppStyle private var style

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(request.title)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            if request.canChooseDay {
                CheckOffDayRow(date: request.date, onChoose: onChooseDay)
                if let note = dayNote {
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Text(request.message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button(action: onCancel) {
                    Text(Strings.General.cancel)
                        .dialogCancelPlate()
                }
                Button(action: onConfirm) {
                    Text(request.preview.isUndo ? Strings.Challenges.takeBack : Strings.Challenges.checkOff)
                        .dialogActionPlate(request.preview.isUndo ? Color.red : style.accent)
                }
                .disabled(!request.canConfirm)
                .opacity(request.canConfirm ? 1 : 0.4)
            }
            .buttonStyle(.bouncy)
            .padding(.top, 4)
        }
        .padding(20)
        .frame(maxWidth: 380)
        .appGlassCard(radius: 28)
        // A solid base, so the board does not shine through the question.
        .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 24, y: 10)
        .accessibilityAddTraits(.isModal)
    }
}

private extension CheckOffCard {
    /// Why the chosen day cannot take the check-off, when it cannot.
    var dayNote: String? {
        switch request.dayChoice {
        case .free: nil
        case .alreadyDone: Strings.Challenges.checkOffDayAlreadyDone
        case .oneTimeDoneOn(let day): Strings.Challenges.checkOffDayOneTimeDone(AppDate.numeric(day))
        }
    }
}

/// The day line of the check-off card: "Today", "Yesterday", and a date picker for any earlier day.
private struct CheckOffDayRow: View {
    let date: Date
    let onChoose: (Date) -> Void
    @AppStyle private var style

    var body: some View {
        HStack(spacing: 8) {
            Text(Strings.Challenges.day)
                .font(.subheadline.weight(.semibold))
            Spacer(minLength: 4)
            chip(Strings.General.today, daysBack: 0)
            chip(Strings.Challenges.checkOffDayYesterday, daysBack: 1)
            DatePicker("", selection: pickerBinding, in: ...AppClock.now, displayedComponents: .date)
                .labelsHidden()
                .appAccentTint()
        }
    }

    /// The picker writes a whole day; today keeps the moment of now, like a tap on today.
    private var pickerBinding: Binding<Date> {
        Binding(get: { date }, set: { onChoose(Self.day(daysBack: Self.daysBack(of: $0))) })
    }

    private func chip(_ title: String, daysBack: Int) -> some View {
        let selected = Self.daysBack(of: date) == daysBack
        return Button { onChoose(Self.day(daysBack: daysBack)) } label: {
            Text(title)
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(selected ? style.accent.opacity(0.25) : Color.secondary.opacity(0.15), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    /// The day `daysBack` days before today: now for today, the start of the day before.
    private static func day(daysBack: Int) -> Date {
        let calendar = Calendar.current
        guard daysBack > 0 else { return AppClock.now }
        return calendar.date(byAdding: .day, value: -daysBack, to: calendar.startOfDay(for: AppClock.now)) ?? AppClock.now
    }

    /// How many days a date lies before today.
    private static func daysBack(of date: Date) -> Int {
        let calendar = Calendar.current
        return max(calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: AppClock.now)).day ?? 0, 0)
    }
}

extension View {
    /// Shows the check-off card for a pending request and runs `onConfirm` on yes.
    func confirmsCheckOff(_ request: Binding<CheckOffRequest?>, onConfirm: @escaping (CheckOffRequest) -> Void) -> some View {
        modifier(CheckOffConfirmationModifier(request: request, onConfirm: onConfirm))
    }
}
