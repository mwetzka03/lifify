import LififyChallenges
import LififyCore
import SwiftUI

/// A tapped challenge waiting for the person to confirm the check-off (or taking it back).
struct CheckOffRequest: Identifiable {
    let id = UUID()
    let challenge: ChallengeItem
    let date: Date
    let preview: CheckOffPreview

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
                    CheckOffCard(request: pending, onCancel: close) {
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
    let onCancel: () -> Void
    let onConfirm: () -> Void
    @AppStyle private var style

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(request.title)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            Text(request.message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button(action: onCancel) {
                    Text(Strings.General.cancel)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(.primary)
                        .background(Color.secondary.opacity(0.16), in: Capsule())
                }
                Button(action: onConfirm) {
                    Text(request.preview.isUndo ? Strings.Challenges.takeBack : Strings.Challenges.checkOff)
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(.white)
                        .background(request.preview.isUndo ? Color.red : style.accent, in: Capsule())
                }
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

extension View {
    /// Shows the check-off card for a pending request and runs `onConfirm` on yes.
    func confirmsCheckOff(_ request: Binding<CheckOffRequest?>, onConfirm: @escaping (CheckOffRequest) -> Void) -> some View {
        modifier(CheckOffConfirmationModifier(request: request, onConfirm: onConfirm))
    }
}
