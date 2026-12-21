import Testing
@testable import NotchCommandCenterCore

@Suite("Notch geometry")
struct NotchGeometryTests {
    @Test("fallback represents a virtual notch for non-notched displays")
    func fallbackRepresentsVirtualNotchForNonNotchedDisplays() {
        #expect(NotchGeometry.fallback == NotchGeometry(hasNotch: false, notchWidth: 200, notchHeight: 32))
    }
}
