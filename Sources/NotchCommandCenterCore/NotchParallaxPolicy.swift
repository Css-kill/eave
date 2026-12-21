import Foundation

public struct NotchParallaxPointer: Equatable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public struct NotchParallaxSurfaceSize: Equatable, Sendable {
    public var width: Double
    public var height: Double

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }
}

public struct NotchParallaxPose: Equatable, Sendable {
    public var contentOffsetX: Double
    public var contentOffsetY: Double
    public var shadowOffsetX: Double
    public var shadowOffsetY: Double
    public var rotationXDegrees: Double
    public var rotationYDegrees: Double
    public var scale: Double

    public static let neutral = NotchParallaxPose(
        contentOffsetX: 0,
        contentOffsetY: 0,
        shadowOffsetX: 0,
        shadowOffsetY: 0,
        rotationXDegrees: 0,
        rotationYDegrees: 0,
        scale: 1
    )

    public init(
        contentOffsetX: Double,
        contentOffsetY: Double,
        shadowOffsetX: Double,
        shadowOffsetY: Double,
        rotationXDegrees: Double,
        rotationYDegrees: Double,
        scale: Double
    ) {
        self.contentOffsetX = contentOffsetX
        self.contentOffsetY = contentOffsetY
        self.shadowOffsetX = shadowOffsetX
        self.shadowOffsetY = shadowOffsetY
        self.rotationXDegrees = rotationXDegrees
        self.rotationYDegrees = rotationYDegrees
        self.scale = max(0, scale)
    }
}

public enum NotchParallaxPolicy {
    public static func pose(
        surfaceState: NotchSurfaceState,
        pointer: NotchParallaxPointer?,
        size: NotchParallaxSurfaceSize,
        reduceMotion: Bool
    ) -> NotchParallaxPose {
        guard
            !reduceMotion,
            let pointer,
            size.width > 0,
            size.height > 0
        else {
            return .neutral
        }

        let intensity = intensity(for: surfaceState)
        guard intensity.contentX > 0 || intensity.contentY > 0 else {
            return .neutral
        }

        let normalizedX = clamp(((pointer.x / size.width) - 0.5) * 2, min: -1, max: 1)
        let normalizedY = clamp(((pointer.y / size.height) - 0.5) * 2, min: -1, max: 1)

        return NotchParallaxPose(
            contentOffsetX: normalizedX * intensity.contentX,
            contentOffsetY: normalizedY * intensity.contentY,
            shadowOffsetX: normalizedX * intensity.shadowX,
            shadowOffsetY: normalizedY * intensity.shadowY,
            rotationXDegrees: normalizedY * intensity.tiltDegrees,
            rotationYDegrees: normalizedX * -intensity.tiltDegrees,
            scale: intensity.scale
        )
    }

    private static func intensity(for state: NotchSurfaceState) -> ParallaxIntensity {
        switch state {
        case .open, .pinned:
            return ParallaxIntensity(contentX: 3.2, contentY: 1.6, shadowX: 2, shadowY: 1.5, tiltDegrees: 1.8, scale: 1.012)
        case .hoverPreview:
            return ParallaxIntensity(contentX: 2.2, contentY: 1.1, shadowX: 1, shadowY: 0.8, tiltDegrees: 1.3, scale: 1.008)
        case .transientEvent:
            return ParallaxIntensity(contentX: 1.8, contentY: 0.9, shadowX: 1, shadowY: 0.8, tiltDegrees: 1.0, scale: 1.006)
        case .hidden, .closed:
            return .none
        }
    }

    private static func clamp(_ value: Double, min: Double, max: Double) -> Double {
        Swift.min(max, Swift.max(min, value))
    }

    private struct ParallaxIntensity: Equatable {
        var contentX: Double
        var contentY: Double
        var shadowX: Double
        var shadowY: Double
        var tiltDegrees: Double
        var scale: Double

        static let none = ParallaxIntensity(
            contentX: 0,
            contentY: 0,
            shadowX: 0,
            shadowY: 0,
            tiltDegrees: 0,
            scale: 1
        )
    }
}
