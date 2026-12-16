import Foundation
import Observation

/// The level the app celebrates for a moment, right after the person reached it.
@MainActor
@Observable
public final class LevelCelebration {
    /// The one celebration the app shows.
    public static let shared = LevelCelebration()

    /// The level to celebrate now, or `nil` when nothing is shown.
    public private(set) var level: Int?

    public init() {}

    /// The level to celebrate after a settle: the highest newly paid level, or `nil` when no level
    /// was reached. The first check only counts the past and never celebrates, so the app start
    /// shows nothing.
    ///
    /// - Parameters:
    ///   - paidLevels: The levels the settle paid newly.
    ///   - isFirstCheck: Whether this settle is the first one on this device.
    /// - Returns: The level to celebrate.
    public nonisolated static func levelToCelebrate(paidLevels: [Int], isFirstCheck: Bool) -> Int? {
        guard !isFirstCheck else { return nil }
        return paidLevels.max()
    }

    /// Shows the celebration of a level; a later level replaces an earlier one still on screen.
    public func announce(_ level: Int) {
        self.level = level
    }

    /// Closes the celebration.
    public func dismiss() {
        level = nil
    }
}
