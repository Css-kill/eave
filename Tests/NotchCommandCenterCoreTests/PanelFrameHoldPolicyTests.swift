import NotchCommandCenterCore
import Testing

@Suite("Panel frame hold policy")
struct PanelFrameHoldPolicyTests {
    @Test("a HUD returning to the closed surface keeps the window until the shell has narrowed")
    func hudReturnHolds() {
        #expect(PanelFrameHoldPolicy.holdsFrame(
            from: .transientEvent, to: .closed,
            currentWidth: 432, currentHeight: 38, targetWidth: 336, targetHeight: 38
        ))
    }

    @Test("leaving a hover preview or the open panel also holds")
    func otherShrinksHold() {
        #expect(PanelFrameHoldPolicy.holdsFrame(
            from: .hoverPreview, to: .closed,
            currentWidth: 400, currentHeight: 60, targetWidth: 336, targetHeight: 38
        ))
        #expect(PanelFrameHoldPolicy.holdsFrame(
            from: .open, to: .closed,
            currentWidth: 580, currentHeight: 230, targetWidth: 336, targetHeight: 38
        ))
    }

    @Test("growing, staying the same size or opening never holds")
    func growthDoesNotHold() {
        #expect(!PanelFrameHoldPolicy.holdsFrame(
            from: .closed, to: .transientEvent,
            currentWidth: 336, currentHeight: 38, targetWidth: 432, targetHeight: 38
        ))
        #expect(!PanelFrameHoldPolicy.holdsFrame(
            from: .transientEvent, to: .open,
            currentWidth: 432, currentHeight: 38, targetWidth: 580, targetHeight: 230
        ))
        #expect(!PanelFrameHoldPolicy.holdsFrame(
            from: .closed, to: .closed,
            currentWidth: 432, currentHeight: 38, targetWidth: 336, targetHeight: 38
        ))
    }
}
