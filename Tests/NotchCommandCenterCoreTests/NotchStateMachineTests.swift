import Testing
@testable import NotchCommandCenterCore

@Suite("Notch state machine")
struct NotchStateMachineTests {
    @Test("hover opens preview from closed state")
    func hoverOpensPreviewFromClosedState() {
        var machine = NotchStateMachine(initialState: .closed)

        let state = machine.handle(.mouseEnteredHotZone)

        #expect(state == .hoverPreview)
        #expect(machine.state == .hoverPreview)
    }

    @Test("shortcut opens and closes the surface")
    func shortcutTogglesOpenAndClosed() {
        var machine = NotchStateMachine(initialState: .closed)

        #expect(machine.handle(.shortcutToggle) == .open)
        #expect(machine.handle(.shortcutToggle) == .closed)
    }

    @Test("file drag opens the surface without unpinning")
    func fileDragOpensSurfaceWithoutUnpinning() {
        var closedMachine = NotchStateMachine(initialState: .closed)
        var hoverMachine = NotchStateMachine(initialState: .hoverPreview)
        var transientMachine = NotchStateMachine(initialState: .transientEvent)
        var openMachine = NotchStateMachine(initialState: .open)
        var pinnedMachine = NotchStateMachine(initialState: .pinned)
        var hiddenMachine = NotchStateMachine(initialState: .hidden)

        #expect(closedMachine.handle(.fileDragEntered) == .open)
        #expect(hoverMachine.handle(.fileDragEntered) == .open)
        #expect(transientMachine.handle(.fileDragEntered) == .open)
        #expect(openMachine.handle(.fileDragEntered) == .open)
        #expect(pinnedMachine.handle(.fileDragEntered) == .pinned)
        #expect(hiddenMachine.handle(.fileDragEntered) == .hidden)
    }

    @Test("pinned surface ignores hover exit until unpinned")
    func pinnedSurfaceIgnoresHoverExit() {
        var machine = NotchStateMachine(initialState: .open)

        #expect(machine.handle(.clickPin) == .pinned)
        #expect(machine.handle(.mouseExitedSurface) == .pinned)
        #expect(machine.handle(.clickPin) == .open)
        #expect(machine.handle(.mouseExitedSurface) == .closed)
    }

    @Test("screen lock hides the surface")
    func screenLockHidesSurface() {
        var machine = NotchStateMachine(initialState: .pinned)

        #expect(machine.handle(.screenLocked) == .hidden)
        #expect(machine.handle(.displayChanged) == .closed)
    }

    @Test("system transient event expands only from compact states")
    func transientEventExpandsOnlyFromCompactStates() {
        var closedMachine = NotchStateMachine(initialState: .closed)
        var hoverMachine = NotchStateMachine(initialState: .hoverPreview)
        var openMachine = NotchStateMachine(initialState: .open)
        var pinnedMachine = NotchStateMachine(initialState: .pinned)
        var hiddenMachine = NotchStateMachine(initialState: .hidden)

        #expect(closedMachine.handle(.systemTransientEvent) == .transientEvent)
        #expect(hoverMachine.handle(.systemTransientEvent) == .transientEvent)
        #expect(openMachine.handle(.systemTransientEvent) == .open)
        #expect(pinnedMachine.handle(.systemTransientEvent) == .pinned)
        #expect(hiddenMachine.handle(.systemTransientEvent) == .hidden)
    }

    @Test("swipe open follows the M2 transition table")
    func swipeOpenFollowsM2TransitionTable() {
        let cases: [(NotchSurfaceState, NotchSurfaceState)] = [
            (.hidden, .hidden),
            (.closed, .open),
            (.hoverPreview, .open),
            (.open, .open),
            (.pinned, .pinned),
            (.transientEvent, .open)
        ]

        for (initial, expected) in cases {
            var machine = NotchStateMachine(initialState: initial)
            #expect(machine.handle(.swipeOpen) == expected)
        }
    }

    @Test("swipe close follows the M2 transition table")
    func swipeCloseFollowsM2TransitionTable() {
        let cases: [(NotchSurfaceState, NotchSurfaceState)] = [
            (.hidden, .hidden),
            (.closed, .closed),
            (.hoverPreview, .closed),
            (.open, .closed),
            (.pinned, .closed),
            (.transientEvent, .closed)
        ]

        for (initial, expected) in cases {
            var machine = NotchStateMachine(initialState: initial)
            #expect(machine.handle(.swipeClose) == expected)
        }
    }
}
