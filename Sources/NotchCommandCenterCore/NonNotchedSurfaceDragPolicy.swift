import Foundation

/// Shared drag rules for repositioning the command surface on displays without a notch.
public enum NonNotchedSurfaceDragPolicy {
    // The top portion of an overlay window can sit behind the system menu bar.
    // Keep this tall enough to leave a reliable, visible grab area below it.
    public static let topGrabHeight: Double = 96
    public static let activationThreshold: Double = 12
    public static let horizontalDominanceRatio: Double = 1.4

    public static func hasHorizontalIntent(deltaX: Double, deltaY: Double) -> Bool {
        abs(deltaX) > abs(deltaY)
    }

    public static func shouldActivate(deltaX: Double, deltaY: Double) -> Bool {
        abs(deltaX) >= activationThreshold
            && abs(deltaX) >= abs(deltaY) * horizontalDominanceRatio
    }

    public static func anchorX(
        fromNormalizedPosition position: Double,
        screenMinX: Double,
        screenWidth: Double,
        maximumSurfaceWidth: Double
    ) -> Double {
        let range = validAnchorRange(
            screenMinX: screenMinX,
            screenWidth: screenWidth,
            maximumSurfaceWidth: maximumSurfaceWidth
        )
        guard range.lowerBound < range.upperBound else { return range.lowerBound }
        return range.lowerBound + (range.upperBound - range.lowerBound) * clamp(position)
    }

    public static func clampedAnchorX(
        startAnchorX: Double,
        dragDeltaX: Double,
        screenMinX: Double,
        screenWidth: Double,
        maximumSurfaceWidth: Double
    ) -> Double {
        let range = validAnchorRange(
            screenMinX: screenMinX,
            screenWidth: screenWidth,
            maximumSurfaceWidth: maximumSurfaceWidth
        )
        return min(range.upperBound, max(range.lowerBound, startAnchorX + dragDeltaX))
    }

    public static func normalizedPosition(
        forAnchorX anchorX: Double,
        screenMinX: Double,
        screenWidth: Double,
        maximumSurfaceWidth: Double
    ) -> Double {
        let range = validAnchorRange(
            screenMinX: screenMinX,
            screenWidth: screenWidth,
            maximumSurfaceWidth: maximumSurfaceWidth
        )
        guard range.lowerBound < range.upperBound else { return 0.5 }
        return clamp((anchorX - range.lowerBound) / (range.upperBound - range.lowerBound))
    }

    private static func validAnchorRange(
        screenMinX: Double,
        screenWidth: Double,
        maximumSurfaceWidth: Double
    ) -> ClosedRange<Double> {
        let width = max(0, screenWidth)
        let surfaceWidth = min(width, max(0, maximumSurfaceWidth))
        let center = screenMinX + width / 2
        let halfSurfaceWidth = surfaceWidth / 2
        let minimum = screenMinX + halfSurfaceWidth
        let maximum = screenMinX + width - halfSurfaceWidth
        guard minimum <= maximum else { return center...center }
        return minimum...maximum
    }

    private static func clamp(_ value: Double) -> Double {
        guard value.isFinite else { return 0.5 }
        return min(1, max(0, value))
    }
}
