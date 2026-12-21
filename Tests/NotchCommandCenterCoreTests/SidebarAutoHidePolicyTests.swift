import Testing
@testable import NotchCommandCenterCore

@Suite("Sidebar auto-hide")
struct SidebarAutoHidePolicyTests {
    @Test("closes after the pointer leaves, however it was opened")
    func closesAfterThePointerLeaves() {
        #expect(SidebarAutoHidePolicy.shouldClose(openedByHover: true, pointerHasVisited: true, awayFor: 0.5))
        #expect(!SidebarAutoHidePolicy.shouldClose(openedByHover: true, pointerHasVisited: true, awayFor: 0.2))
        #expect(SidebarAutoHidePolicy.shouldClose(openedByHover: false, pointerHasVisited: true, awayFor: 0.9))
        #expect(!SidebarAutoHidePolicy.shouldClose(openedByHover: false, pointerHasVisited: true, awayFor: 0.5))
    }

    @Test("stays out while the pointer is on it or has not reached it")
    func staysOutUntilVisitedAndLeft() {
        #expect(!SidebarAutoHidePolicy.shouldClose(openedByHover: true, pointerHasVisited: true, awayFor: nil))
        #expect(!SidebarAutoHidePolicy.shouldClose(openedByHover: false, pointerHasVisited: false, awayFor: 5))
    }

    @Test("a sidebar kept open stays, wherever the pointer or the keyboard goes")
    func keptOpenStays() {
        #expect(!SidebarAutoHidePolicy.shouldClose(openedByHover: true, pointerHasVisited: true, awayFor: 60, isKeptOpen: true))
        #expect(!SidebarAutoHidePolicy.shouldCloseOnFocusLoss(pointerIsInside: false, isKeptOpen: true))
        #expect(SidebarAutoHidePolicy.shouldCloseOnFocusLoss(pointerIsInside: false, isKeptOpen: false))
        #expect(!SidebarAutoHidePolicy.shouldCloseOnFocusLoss(pointerIsInside: true, isKeptOpen: false))
    }
}
