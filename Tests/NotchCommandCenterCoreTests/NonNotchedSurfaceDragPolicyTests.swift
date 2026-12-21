import Testing
@testable import NotchCommandCenterCore

@Suite("Non-notched surface drag policy")
struct NonNotchedSurfaceDragPolicyTests {
    @Test("keeps a visible header grab area below the menu bar")
    func keepsVisibleHeaderGrabArea() {
        #expect(NonNotchedSurfaceDragPolicy.topGrabHeight >= 96)
    }

    @Test("requires a deliberate horizontal drag")
    func requiresADeliberateHorizontalDrag() {
        #expect(NonNotchedSurfaceDragPolicy.shouldActivate(deltaX: 13, deltaY: 2))
        #expect(NonNotchedSurfaceDragPolicy.shouldActivate(deltaX: -13, deltaY: -2))
        #expect(!NonNotchedSurfaceDragPolicy.shouldActivate(deltaX: 11, deltaY: 0))
        #expect(!NonNotchedSurfaceDragPolicy.shouldActivate(deltaX: 18, deltaY: 16))
    }

    @Test("keeps expanded surface within the screen while dragging")
    func keepsExpandedSurfaceWithinTheScreenWhileDragging() {
        let left = NonNotchedSurfaceDragPolicy.clampedAnchorX(
            startAnchorX: 640,
            dragDeltaX: -1_000,
            screenMinX: 0,
            screenWidth: 1_280,
            maximumSurfaceWidth: 560
        )
        let right = NonNotchedSurfaceDragPolicy.clampedAnchorX(
            startAnchorX: 640,
            dragDeltaX: 1_000,
            screenMinX: 0,
            screenWidth: 1_280,
            maximumSurfaceWidth: 560
        )

        #expect(left == 280)
        #expect(right == 1_000)
    }

    @Test("position round trips through a normalized value")
    func positionRoundTripsThroughANormalizedValue() {
        let anchor = NonNotchedSurfaceDragPolicy.anchorX(
            fromNormalizedPosition: 0.25,
            screenMinX: 100,
            screenWidth: 1_200,
            maximumSurfaceWidth: 600
        )
        let position = NonNotchedSurfaceDragPolicy.normalizedPosition(
            forAnchorX: anchor,
            screenMinX: 100,
            screenWidth: 1_200,
            maximumSurfaceWidth: 600
        )

        #expect(position == 0.25)
    }
}
