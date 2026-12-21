public enum ScrollGesturePhase: Equatable, Sendable {
    case began
    case changed
    case ended
    case cancelled
}

public enum GestureOutcome: Equatable, Sendable {
    case swipeOpen
    case swipeClose
    case mediaNext
    case mediaPrevious
    case mediaSeekForward
    case mediaSeekBackward
}

public struct ScrollGestureProgress: Equatable, Sendable {
    public var normalizedY: Double

    public init(normalizedY: Double) {
        self.normalizedY = Self.clamp(normalizedY)
    }

    private static func clamp(_ value: Double) -> Double {
        min(1, max(-1, value))
    }
}

public enum ScrollGestureResult: Equatable, Sendable {
    case progress(ScrollGestureProgress)
    case outcome(GestureOutcome)
}

public struct ScrollGestureRecognizer: Equatable, Sendable {
    public static let verticalTriggerThreshold: Double = 40
    private static let progressNoiseThreshold: Double = 0.05

    private var accumulatedX: Double = 0
    private var accumulatedY: Double = 0
    private var hasTriggered = false
    private var isTracking = false

    public init() {}

    public mutating func update(
        deltaX: Double,
        deltaY: Double,
        phase: ScrollGesturePhase,
        mediaSwipeAllowed: Bool,
        verticalSwipeAllowed: Bool = true,
        seekMode: Bool = false
    ) -> GestureOutcome? {
        guard let result = updateWithProgress(
            deltaX: deltaX,
            deltaY: deltaY,
            phase: phase,
            mediaSwipeAllowed: mediaSwipeAllowed,
            verticalSwipeAllowed: verticalSwipeAllowed,
            seekMode: seekMode
        ) else {
            return nil
        }

        if case .outcome(let outcome) = result {
            return outcome
        }

        return nil
    }

    public mutating func updateWithProgress(
        deltaX: Double,
        deltaY: Double,
        phase: ScrollGesturePhase,
        mediaSwipeAllowed: Bool,
        verticalSwipeAllowed: Bool = true,
        seekMode: Bool = false
    ) -> ScrollGestureResult? {
        switch phase {
        case .began:
            reset(keepTracking: true)
        case .ended, .cancelled:
            let shouldResetProgress = isTracking && abs(accumulatedY) > 0
            reset(keepTracking: false)
            return shouldResetProgress ? .progress(ScrollGestureProgress(normalizedY: 0)) : nil
        case .changed:
            if !isTracking {
                reset(keepTracking: true)
            }
        }

        guard !hasTriggered else { return nil }

        accumulatedX += deltaX
        accumulatedY += deltaY

        if
            mediaSwipeAllowed,
            abs(accumulatedX) > abs(accumulatedY) * 1.5,
            abs(accumulatedX) >= (seekMode ? 20 : 60)
        {
            if seekMode {
                let outcome: GestureOutcome = accumulatedX < 0 ? .mediaSeekForward : .mediaSeekBackward
                accumulatedX = 0
                accumulatedY = 0
                return .outcome(outcome)
            } else {
                hasTriggered = true
                return .outcome(accumulatedX < 0 ? .mediaNext : .mediaPrevious)
            }
        }

        if verticalSwipeAllowed {
            let normalizedProgress = accumulatedY / Self.verticalTriggerThreshold
            if normalizedProgress >= 1 {
                hasTriggered = true
                return .outcome(.swipeOpen)
            }

            if normalizedProgress <= -1 {
                hasTriggered = true
                return .outcome(.swipeClose)
            }

            if abs(normalizedProgress) >= Self.progressNoiseThreshold {
                return .progress(ScrollGestureProgress(normalizedY: normalizedProgress))
            }
        }

        return nil
    }

    private mutating func reset(keepTracking: Bool) {
        accumulatedX = 0
        accumulatedY = 0
        hasTriggered = false
        isTracking = keepTracking
    }
}
