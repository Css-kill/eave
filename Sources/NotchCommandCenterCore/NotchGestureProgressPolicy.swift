public struct NotchGestureProgressPose: Equatable, Sendable {
    public var normalizedProgress: Double
    public var windowWidthExpansion: Double
    public var windowHeightExpansion: Double
    public var contentOffsetY: Double
    public var contentBlurRadius: Double
    public var contentOpacity: Double
    public var shadowRadiusExpansion: Double

    public static let neutral = NotchGestureProgressPose(
        normalizedProgress: 0,
        windowWidthExpansion: 0,
        windowHeightExpansion: 0,
        contentOffsetY: 0,
        contentBlurRadius: 0,
        contentOpacity: 1,
        shadowRadiusExpansion: 0
    )

    public init(
        normalizedProgress: Double,
        windowWidthExpansion: Double,
        windowHeightExpansion: Double,
        contentOffsetY: Double,
        contentBlurRadius: Double,
        contentOpacity: Double,
        shadowRadiusExpansion: Double
    ) {
        self.normalizedProgress = Self.clamp(normalizedProgress, min: -1, max: 1)
        self.windowWidthExpansion = max(0, windowWidthExpansion)
        self.windowHeightExpansion = max(0, windowHeightExpansion)
        self.contentOffsetY = contentOffsetY
        self.contentBlurRadius = max(0, contentBlurRadius)
        self.contentOpacity = Self.clamp(contentOpacity, min: 0, max: 1)
        self.shadowRadiusExpansion = shadowRadiusExpansion
    }

    private static func clamp(_ value: Double, min: Double, max: Double) -> Double {
        Swift.min(max, Swift.max(min, value))
    }
}

public enum NotchGestureProgressPolicy {
    public static func pose(
        surfaceState: NotchSurfaceState,
        progress: Double,
        reduceMotion: Bool
    ) -> NotchGestureProgressPose {
        let normalized = clamp(progress, min: -1, max: 1)
        guard !reduceMotion, abs(normalized) > 0 else {
            return .neutral
        }

        let amount = abs(normalized)
        switch surfaceState {
        case .closed, .hoverPreview:
            guard normalized > 0 else { return .neutral }
            return NotchGestureProgressPose(
                normalizedProgress: normalized,
                windowWidthExpansion: 28 * amount,
                windowHeightExpansion: 14 * amount,
                contentOffsetY: 2 * amount,
                contentBlurRadius: 0,
                contentOpacity: 1,
                shadowRadiusExpansion: 4 * amount
            )
        case .open, .pinned:
            guard normalized < 0 else { return .neutral }
            return NotchGestureProgressPose(
                normalizedProgress: normalized,
                windowWidthExpansion: 0,
                windowHeightExpansion: 0,
                contentOffsetY: -8 * amount,
                contentBlurRadius: 6 * amount,
                contentOpacity: 1 - 0.28 * amount,
                shadowRadiusExpansion: -4 * amount
            )
        case .hidden, .transientEvent:
            return .neutral
        }
    }

    private static func clamp(_ value: Double, min: Double, max: Double) -> Double {
        Swift.min(max, Swift.max(min, value))
    }
}
