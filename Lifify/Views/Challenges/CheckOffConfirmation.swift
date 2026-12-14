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

/// Asks before a check-off is booked: a small alert with what it brings, to confirm or cancel.
struct CheckOffConfirmationModifier: ViewModifier {
    @Binding var request: CheckOffRequest?
    let onConfirm: (CheckOffRequest) -> Void

    func body(content: Content) -> some View {
        content.alert(
            request?.title ?? "",
            isPresented: Binding(get: { request != nil }, set: { if !$0 { request = nil } }),
            presenting: request
        ) { pending in
            Button(pending.preview.isUndo ? Strings.Challenges.takeBack : Strings.Challenges.checkOff) {
                onConfirm(pending)
            }
            Button(Strings.General.cancel, role: .cancel) {}
        } message: { pending in
            Text(pending.message)
        }
    }
}

extension View {
    /// Shows the check-off question for a pending request and runs `onConfirm` on yes.
    func confirmsCheckOff(_ request: Binding<CheckOffRequest?>, onConfirm: @escaping (CheckOffRequest) -> Void) -> some View {
        modifier(CheckOffConfirmationModifier(request: request, onConfirm: onConfirm))
    }
}
