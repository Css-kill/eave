public struct NotchSurfaceSize: Equatable, Sendable {
    public var width: Double
    public var height: Double

    public init(width: Double, height: Double) {
        self.width = max(0, width)
        self.height = max(0, height)
    }
}

public struct NotchSurfacePlacement: Equatable, Sendable {
    public var topBoundary: Double
    public var isAnchoredToScreenTop: Bool

    public init(topBoundary: Double, isAnchoredToScreenTop: Bool) {
        self.topBoundary = topBoundary
        self.isAnchoredToScreenTop = isAnchoredToScreenTop
    }
}

public enum NotchSurfaceLayout {
    public static let idleWingWidth: Double = 12
    /// Wings of notification HUDs (charging, focus, …), wide enough for
    /// their text whatever the closed wing setting is.
    public static let notificationWingWidth: Double = 130
    /// Wings of the volume and Bluetooth HUDs, wide enough for a level bar
    /// and its value.
    public static let edgeHUDWingWidth: Double = 96
    /// Height of the row a hover preview adds under the notch band.
    public static let hoverPreviewRowHeight: Double = 50
    public static let hoverPreviewWingExpansion: Double = 30
    public static let expandedSelectorChromeHeight: Double = 42
    /// Room the window keeps on each side of the surface for the outline's
    /// concave top corners, which are drawn outside the surface rect.
    public static let shellOutset: Double = 10

    public static func size(
        for state: NotchSurfaceState,
        dimensions: NotchDimensions,
        geometry: NotchGeometry,
        closedActivity: ClosedActivity,
        selectedModule: FeatureID? = nil,
        transientEventKind: TransientEventKind? = nil
    ) -> NotchSurfaceSize {
        switch state {
        case .hidden:
            return closedSize(dimensions: dimensions, geometry: geometry, wingWidth: idleWingWidth)
        case .closed:
            return closedSize(
                dimensions: dimensions,
                geometry: geometry,
                wingWidth: closedWingWidth(dimensions: dimensions, activity: closedActivity),
                minimumHeight: closedMinimumHeight(
                    dimensions: dimensions,
                    geometry: geometry,
                    activity: closedActivity
                )
            )
        case .hoverPreview:
            return closedSize(
                dimensions: dimensions,
                geometry: geometry,
                wingWidth: hoverPreviewWingWidth(dimensions: dimensions, activity: closedActivity),
                minimumHeight: closedHeight(dimensions: dimensions, geometry: geometry) + hoverPreviewRowHeight
            )
        case .transientEvent:
            let baselineHeight = closedHeight(dimensions: dimensions, geometry: geometry)
            return closedSize(
                dimensions: dimensions,
                geometry: geometry,
                wingWidth: transientEventWingWidth(dimensions: dimensions, kind: transientEventKind),
                minimumHeight: TransientEventLayout.surfaceHeight(
                    baselineHeight: baselineHeight,
                    geometry: geometry,
                    kind: transientEventKind
                )
            )
        case .open, .pinned:
            return NotchSurfaceSize(
                width: dimensions.expandedWidth,
                height: expandedHeight(dimensions: dimensions, geometry: geometry, module: selectedModule)
            )
        }
    }

    /// Expanded modules share one stable outer shell so switching tabs does not
    /// resize the notch surface.
    public static func expandedHeight(
        dimensions: NotchDimensions,
        geometry _: NotchGeometry,
        module _: FeatureID?
    ) -> Double {
        dimensions.expandedHeight
    }

    public static func expandedContentStageHeight(
        dimensions: NotchDimensions,
        geometry: NotchGeometry
    ) -> Double {
        max(
            0,
            dimensions.expandedHeight
                - expandedOcclusionBandHeight(geometry: geometry)
                - expandedSelectorChromeHeight
        )
    }

    /// The default notched-display stage height used by module layout tests.
    public static func expandedContentHeight(for _: FeatureID) -> Double {
        NotchDimensions().expandedHeight
            - expandedOcclusionBandHeight(geometry: NotchGeometry(hasNotch: true, notchWidth: 214, notchHeight: 32))
            - expandedSelectorChromeHeight
    }

    public static func closedWingWidth(dimensions: NotchDimensions, activity: ClosedActivity) -> Double {
        activity.hasContent ? min(max(dimensions.wingWidth, NotchDimensions.wingWidthRange.lowerBound), NotchDimensions.wingWidthRange.upperBound) : idleWingWidth
    }

    public static func hoverPreviewWingWidth(dimensions: NotchDimensions, activity: ClosedActivity) -> Double {
        max(closedWingWidth(dimensions: dimensions, activity: activity), 70) + hoverPreviewWingExpansion
    }

    public static func transientEventWingWidth(dimensions: NotchDimensions, kind: TransientEventKind?) -> Double {
        guard let kind, TransientEventLayout.usesNotchEdgeHUD(for: kind) else {
            return notificationWingWidth
        }

        return edgeHUDWingWidth
    }

    private static func closedSize(
        dimensions: NotchDimensions,
        geometry: NotchGeometry,
        wingWidth: Double,
        minimumHeight: Double? = nil
    ) -> NotchSurfaceSize {
        let height = max(minimumHeight ?? 0, closedHeight(dimensions: dimensions, geometry: geometry))
        let width = geometry.notchWidth + wingWidth * 2
        return NotchSurfaceSize(width: width, height: height)
    }

    private static func closedHeight(dimensions: NotchDimensions, geometry: NotchGeometry) -> Double {
        geometry.hasNotch ? geometry.notchHeight : dimensions.closedHeight
    }

    private static func expandedOcclusionBandHeight(geometry: NotchGeometry) -> Double {
        geometry.hasNotch ? geometry.notchHeight : 6
    }

    private static func closedMinimumHeight(
        dimensions _: NotchDimensions,
        geometry _: NotchGeometry,
        activity _: ClosedActivity
    ) -> Double? {
        nil
    }

    public static func placement(
        geometry _: NotchGeometry,
        screenMaxY: Double,
        visibleFrameMaxY _: Double
    ) -> NotchSurfacePlacement {
        NotchSurfacePlacement(topBoundary: screenMaxY, isAnchoredToScreenTop: true)
    }
}
