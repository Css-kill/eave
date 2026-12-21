import Testing
@testable import NotchCommandCenterCore

@Suite("Notch motion policy")
struct NotchMotionPolicyTests {
    @Test("motion tokens match the approved interaction spec")
    func motionTokensMatchApprovedInteractionSpec() {
        #expect(NotchMotionPolicy.timing(.surfaceOpen).duration == 0.42)
        #expect(NotchMotionPolicy.timing(.surfaceOpen).curve == .spring(response: 0.42, dampingFraction: 0.80))
        #expect(NotchMotionPolicy.timing(.surfaceClose).duration == 0.45)
        #expect(NotchMotionPolicy.timing(.surfaceClose).curve == .spring(response: 0.45, dampingFraction: 1.00))
        #expect(NotchMotionPolicy.timing(.surfacePreview).duration == 0.30)
        #expect(NotchMotionPolicy.timing(.surfaceResize).duration == 0.28)
        #expect(NotchMotionPolicy.timing(.surfaceGesture).curve == .smooth)
        #expect(NotchMotionPolicy.timing(.moduleSwitch).duration == 0.20)
        #expect(NotchMotionPolicy.timing(.hudIn).duration == 0.24)
        #expect(NotchMotionPolicy.timing(.hudOut).duration == 0.18)
        #expect(NotchMotionPolicy.timing(.parallaxTrack).duration == 0.10)
        #expect(NotchMotionPolicy.timing(.parallaxSettle).duration == 0.35)
        #expect(NotchMotionPolicy.timing(.listInsert).curve == .spring(response: 0.26, dampingFraction: 0.82))
        #expect(NotchMotionPolicy.timing(.listRemove).curve == .easeIn)
    }

    @Test("surface state changes use semantic motion tokens")
    func surfaceStateChangesUseSemanticMotionTokens() {
        #expect(NotchMotionPolicy.surfaceTiming(to: .hoverPreview).token == .surfacePreview)
        #expect(NotchMotionPolicy.surfaceTiming(to: .open).token == .surfaceOpen)
        #expect(NotchMotionPolicy.surfaceTiming(to: .pinned).token == .surfaceOpen)
        #expect(NotchMotionPolicy.surfaceTiming(to: .closed).token == .surfaceClose)
        #expect(NotchMotionPolicy.surfaceTiming(to: .transientEvent).token == .hudIn)
        #expect(NotchMotionPolicy.surfaceTiming(to: .hidden).duration == 0)
        #expect(NotchMotionPolicy.surfaceTiming(to: .open, isSameStateResize: true).token == .surfaceResize)
    }

    @Test("reduced motion keeps opacity and live progress while removing travel")
    func reducedMotionKeepsOpacityAndLiveProgressWhileRemovingTravel() {
        #expect(NotchMotionPolicy.transition(.moduleSwitch, reduceMotion: false) == .offset(points: 8))
        #expect(NotchMotionPolicy.transition(.moduleSwitch, reduceMotion: true) == .opacity)
        #expect(NotchMotionPolicy.transition(.listInsert, reduceMotion: true) == .opacity)
        #expect(NotchMotionPolicy.transition(.surfaceOpen, reduceMotion: true) == .opacity)
        #expect(NotchMotionPolicy.timing(.liveProgress).curve == .linear)
        #expect(NotchMotionPolicy.timing(.liveProgress).duration == 1.0)
    }

    @Test("surface open choreography keeps content in one continuous morph")
    func surfaceOpenChoreographyKeepsContentInOneContinuousMorph() {
        let choreography = NotchMotionPolicy.surfaceOpenChoreography()

        #expect(choreography.surfaceToken == .surfaceOpen)
        #expect(choreography.surfaceDuration == 0.42)
        #expect(choreography.selectorRevealDelay == 0)
        #expect(choreography.contentRevealDelay == 0)
        #expect(choreography.contentRevealDuration == 0)
        #expect(choreography.contentTravel == 0)
        #expect(choreography.expandedViewAttachesImmediately)
        #expect(!choreography.selectorStartsAtSurfaceEdge)
        #expect(choreography.occlusionBandAnchored)
    }

    @Test("parallax tracks pointer subtly while respecting state and accessibility")
    func parallaxTracksPointerSubtlyWhileRespectingStateAndAccessibility() {
        let size = NotchParallaxSurfaceSize(width: 400, height: 200)
        let lowerTrailing = NotchParallaxPointer(x: 400, y: 200)
        let upperLeading = NotchParallaxPointer(x: 0, y: 0)

        #expect(
            NotchParallaxPolicy.pose(
                surfaceState: .open,
                pointer: lowerTrailing,
                size: size,
                reduceMotion: false
            ) == NotchParallaxPose(
                contentOffsetX: 3.2,
                contentOffsetY: 1.6,
                shadowOffsetX: 2,
                shadowOffsetY: 1.5,
                rotationXDegrees: 1.8,
                rotationYDegrees: -1.8,
                scale: 1.012
            )
        )
        #expect(
            NotchParallaxPolicy.pose(
                surfaceState: .hoverPreview,
                pointer: upperLeading,
                size: size,
                reduceMotion: false
            ) == NotchParallaxPose(
                contentOffsetX: -2.2,
                contentOffsetY: -1.1,
                shadowOffsetX: -1,
                shadowOffsetY: -0.8,
                rotationXDegrees: -1.3,
                rotationYDegrees: 1.3,
                scale: 1.008
            )
        )
        #expect(
            NotchParallaxPolicy.pose(
                surfaceState: .closed,
                pointer: lowerTrailing,
                size: size,
                reduceMotion: false
            ) == .neutral
        )
        #expect(
            NotchParallaxPolicy.pose(
                surfaceState: .open,
                pointer: lowerTrailing,
                size: size,
                reduceMotion: true
            ) == .neutral
        )
    }

    @Test("gesture progress previews surface without committing state")
    func gestureProgressPreviewsSurfaceWithoutCommittingState() {
        #expect(
            NotchGestureProgressPolicy.pose(
                surfaceState: .closed,
                progress: 0.5,
                reduceMotion: false
            ) == NotchGestureProgressPose(
                normalizedProgress: 0.5,
                windowWidthExpansion: 14,
                windowHeightExpansion: 7,
                contentOffsetY: 1,
                contentBlurRadius: 0,
                contentOpacity: 1,
                shadowRadiusExpansion: 2
            )
        )
        #expect(
            NotchGestureProgressPolicy.pose(
                surfaceState: .open,
                progress: -0.5,
                reduceMotion: false
            ) == NotchGestureProgressPose(
                normalizedProgress: -0.5,
                windowWidthExpansion: 0,
                windowHeightExpansion: 0,
                contentOffsetY: -4,
                contentBlurRadius: 3,
                contentOpacity: 0.86,
                shadowRadiusExpansion: -2
            )
        )
        #expect(
            NotchGestureProgressPolicy.pose(
                surfaceState: .closed,
                progress: 0.5,
                reduceMotion: true
            ) == .neutral
        )
    }
}
