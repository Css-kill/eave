import Testing
@testable import NotchCommandCenterCore

@Suite("Scroll gesture recognizer")
struct ScrollGestureRecognizerTests {
    @Test("vertical accumulated delta opens and closes once per gesture")
    func verticalAccumulatedDeltaOpensAndClosesOncePerGesture() {
        var recognizer = ScrollGestureRecognizer()

        #expect(recognizer.update(deltaX: 0, deltaY: 20, phase: .began, mediaSwipeAllowed: false) == nil)
        #expect(recognizer.update(deltaX: 0, deltaY: 22, phase: .changed, mediaSwipeAllowed: false) == .swipeOpen)
        #expect(recognizer.update(deltaX: 0, deltaY: 100, phase: .changed, mediaSwipeAllowed: false) == nil)
        #expect(recognizer.update(deltaX: 0, deltaY: 0, phase: .ended, mediaSwipeAllowed: false) == nil)

        #expect(recognizer.update(deltaX: 0, deltaY: -41, phase: .began, mediaSwipeAllowed: false) == .swipeClose)
    }

    @Test("vertical gesture reports progress before threshold and resets on end")
    func verticalGestureReportsProgressBeforeThresholdAndResetsOnEnd() {
        var recognizer = ScrollGestureRecognizer()

        #expect(
            recognizer.updateWithProgress(deltaX: 0, deltaY: 10, phase: .began, mediaSwipeAllowed: false)
                == .progress(ScrollGestureProgress(normalizedY: 0.25))
        )
        #expect(
            recognizer.updateWithProgress(deltaX: 0, deltaY: 0, phase: .ended, mediaSwipeAllowed: false)
                == .progress(ScrollGestureProgress(normalizedY: 0))
        )
    }

    @Test("vertical gesture reports outcome at threshold")
    func verticalGestureReportsOutcomeAtThreshold() {
        var recognizer = ScrollGestureRecognizer()

        #expect(
            recognizer.updateWithProgress(deltaX: 0, deltaY: 41, phase: .began, mediaSwipeAllowed: false)
                == .outcome(.swipeOpen)
        )
    }

    @Test("horizontal dominant media swipe maps to next and previous")
    func horizontalDominantMediaSwipeMapsToNextAndPrevious() {
        var recognizer = ScrollGestureRecognizer()

        #expect(recognizer.update(deltaX: -62, deltaY: 8, phase: .began, mediaSwipeAllowed: true) == .mediaNext)
        #expect(recognizer.update(deltaX: 0, deltaY: 0, phase: .ended, mediaSwipeAllowed: true) == nil)
        #expect(recognizer.update(deltaX: 64, deltaY: 6, phase: .began, mediaSwipeAllowed: true) == .mediaPrevious)
    }

    @Test("seek mode maps smaller horizontal deltas to seek outcomes")
    func seekModeMapsSmallerHorizontalDeltasToSeekOutcomes() {
        var recognizer = ScrollGestureRecognizer()

        #expect(recognizer.update(deltaX: -20, deltaY: 1, phase: .began, mediaSwipeAllowed: true, seekMode: true) == .mediaSeekForward)
        #expect(recognizer.update(deltaX: -20, deltaY: 0, phase: .changed, mediaSwipeAllowed: true, seekMode: true) == .mediaSeekForward)
        #expect(recognizer.update(deltaX: 0, deltaY: 0, phase: .ended, mediaSwipeAllowed: true, seekMode: true) == nil)
        #expect(recognizer.update(deltaX: 20, deltaY: 1, phase: .began, mediaSwipeAllowed: true, seekMode: true) == .mediaSeekBackward)
        #expect(recognizer.update(deltaX: 20, deltaY: 0, phase: .changed, mediaSwipeAllowed: true, seekMode: true) == .mediaSeekBackward)
    }

    @Test("horizontal gesture is ignored when media swipe is unavailable")
    func horizontalGestureIsIgnoredWhenMediaSwipeIsUnavailable() {
        var recognizer = ScrollGestureRecognizer()

        #expect(recognizer.update(deltaX: -80, deltaY: 4, phase: .began, mediaSwipeAllowed: false) == nil)
    }

    @Test("disabled vertical gestures do not consume media swipes")
    func disabledVerticalGesturesDoNotConsumeMediaSwipes() {
        var recognizer = ScrollGestureRecognizer()

        #expect(recognizer.update(
            deltaX: 0,
            deltaY: 44,
            phase: .began,
            mediaSwipeAllowed: true,
            verticalSwipeAllowed: false
        ) == nil)
        #expect(recognizer.update(
            deltaX: -80,
            deltaY: 0,
            phase: .changed,
            mediaSwipeAllowed: true,
            verticalSwipeAllowed: false
        ) == .mediaNext)
    }

    @Test("diagonal movement must be strongly horizontal to trigger media")
    func diagonalMovementMustBeStronglyHorizontalToTriggerMedia() {
        var recognizer = ScrollGestureRecognizer()

        #expect(recognizer.update(deltaX: -60, deltaY: 45, phase: .began, mediaSwipeAllowed: true) == .swipeOpen)
    }
}
