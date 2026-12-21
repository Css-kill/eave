import AppKit
import NotchCommandCenterCore

struct ScreenGeometryService {
    func targetScreen(settings: AppSettings) -> NSScreen? {
        switch settings.displayPolicy {
        case .notchedPreferred:
            return NSScreen.screens.first { notchGeometry(on: $0).hasNotch }
                ?? NSScreen.main
                ?? NSScreen.screens.first
        case .main:
            return NSScreen.main ?? NSScreen.screens.first
        case .mouse:
            let mouseLocation = NSEvent.mouseLocation
            return NSScreen.screens.first { $0.frame.contains(mouseLocation) }
                ?? NSScreen.main
                ?? NSScreen.screens.first
        }
    }

    func targetScreen() -> NSScreen? {
        NSScreen.screens.first { notchGeometry(on: $0).hasNotch }
            ?? NSScreen.main
            ?? NSScreen.screens.first
    }

    func notchGeometry(on screen: NSScreen) -> NotchGeometry {
        guard let notchGap = hardwareNotchGap(on: screen) else {
            return .fallback
        }

        return NotchGeometry(
            hasNotch: true,
            notchWidth: Double(notchGap.width),
            notchHeight: Double(screen.safeAreaInsets.top)
        )
    }

    func growthAnchorX(on screen: NSScreen) -> CGFloat {
        guard let notchGap = hardwareNotchGap(on: screen) else {
            return screen.frame.midX
        }

        return notchGap.midX
    }

    func frame(
        for state: NotchSurfaceState,
        settings: AppSettings,
        on screen: NSScreen,
        closedActivity: ClosedActivity,
        selectedModule: FeatureID? = nil,
        transientEventKind: TransientEventKind? = nil,
        anchoredAtX anchorX: CGFloat? = nil
    ) -> NSRect {
        let dimensions = settings.dimensions
        let geometry = notchGeometry(on: screen)
        let surfaceSize = NotchSurfaceLayout.size(
            for: state,
            dimensions: dimensions,
            geometry: geometry,
            closedActivity: closedActivity,
            selectedModule: selectedModule,
            transientEventKind: transientEventKind
        )
        let size = NSSize(width: surfaceSize.width, height: surfaceSize.height)
        let topOffset = max(0, dimensions.topOffset)
        let placement = NotchSurfaceLayout.placement(
            geometry: geometry,
            screenMaxY: Double(screen.frame.maxY),
            visibleFrameMaxY: Double(screen.visibleFrame.maxY)
        )
        let y = CGFloat(placement.topBoundary) - size.height - topOffset
        // The surface is centred in a slightly wider window so its outline
        // can flare past the surface rect at the top corners.
        let outset = CGFloat(NotchSurfaceLayout.shellOutset)
        let x = (anchorX ?? growthAnchorX(on: screen)) - size.width / 2 - outset
        return NSRect(x: x.rounded(), y: y.rounded(), width: size.width + outset * 2, height: size.height)
    }

    private func hardwareNotchGap(on screen: NSScreen) -> CGRect? {
        guard
            screen.safeAreaInsets.top > 0,
            let leftArea = screen.auxiliaryTopLeftArea,
            let rightArea = screen.auxiliaryTopRightArea,
            leftArea.width > 1,
            leftArea.height > 1,
            rightArea.width > 1,
            rightArea.height > 1,
            leftArea.maxX < rightArea.minX
        else {
            return nil
        }

        return CGRect(
            x: leftArea.maxX,
            y: max(leftArea.minY, rightArea.minY),
            width: rightArea.minX - leftArea.maxX,
            height: max(leftArea.height, rightArea.height)
        )
    }
}
