import Foundation
import Testing
@testable import Lifify

extension LififyRuleTests {
    /// The groups of the Ultron page and the "all off" button of each.
    @Suite("Ultron area groups")
    @MainActor
    struct UltronAreaGroupTests {
        @Test func everyAreaIsInExactlyOneGroup() {
            let listed = UltronAreaGroup.allCases.flatMap(\.areas)
            #expect(listed.count == Set(listed).count)
            #expect(Set(listed) == Set(UltronAreaName.allCases))
        }

        @Test func switchingAGroupOffLeavesTheOthersAlone() async throws {
            try await withTestStore { _ in
                UltronSettings.enabledAreas = [.bookings, .debts, .challenges, .meals]
                UltronSettings.switchOff(.finance)
                #expect(UltronSettings.enabledAreas == [.challenges, .meals])
                UltronSettings.switchOff(.health)
                #expect(UltronSettings.enabledAreas == [.challenges])
            }
        }

        @Test func withoutCodeAndFolderThePageStaysInSetup() async throws {
            try await withTestStore { _ in
                #expect(UltronSettings.needsSetup)
            }
        }
    }
}
