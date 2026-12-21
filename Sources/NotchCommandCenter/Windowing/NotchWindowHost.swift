import AppKit
import NotchCommandCenterCore
import QuartzCore
import SwiftUI

@MainActor
final class NotchWindowHost {
    private let model: AppModel
    private let panel: NotchPanel
    private let geometryService = ScreenGeometryService()
    private let geometryModel = NotchGeometryModel()
    private var lastFrame: NSRect?
    private var lastSyncedSurfaceState: NotchSurfaceState?
    private var pendingFrameShrinkWorkItem: DispatchWorkItem?
    private var frameShrinkGeneration = 0
    private var lastLayoutLogSignature: LayoutLogSignature?
    private var mediaSeekThrottle = MediaSeekGestureThrottle()
    private var horizontalDragSession: HorizontalDragSession?
    /// The display the panel was last placed on, and a call each time that
    /// changes, so other windows can keep off it.
    private(set) var placedScreen: NSScreen?
    var placedScreenDidChange: (() -> Void)?

    private struct HorizontalDragSession {
        let screen: NSScreen
        let startMouseLocation: CGPoint
        let startAnchorX: CGFloat
        var currentAnchorX: CGFloat
        var isActive = false
    }

    init(model: AppModel) {
        self.model = model
        self.panel = NotchPanel()
        let hostingView = NSHostingView(
            rootView: NotchRootView(
                model: model,
                geometryModel: geometryModel,
                surfaceDragHandleHandler: { [weak self] phase in
                    self?.handleSurfaceDragHandle(phase)
                }
            )
            .refreshesOnLanguageChange(model)
        )
        panel.contentView = hostingView
        panel.horizontalDragEnabled = { [weak self] in
            self?.isHorizontalDragEnabled() ?? false
        }
        panel.horizontalDragHandler = { [weak self] phase, location in
            self?.handleHorizontalDrag(phase, location: location)
        }
        panel.scrollGestureContext = { [weak self] in
            guard let self else {
                return NotchScrollGestureContext(gesturesEnabled: false, mediaSwipeAllowed: false)
            }
            return NotchScrollGestureContext(
                gesturesEnabled: self.model.settings.gesturesEnabled,
                mediaSwipeAllowed: self.mediaSwipeAllowed(),
                mediaSeekMode: self.mediaSeekMode()
            )
        }
        panel.scrollGestureHandler = { [weak self] outcome in
            self?.handleScrollGesture(outcome)
        }
        panel.scrollGestureProgressHandler = { [weak self] progress in
            self?.handleScrollGestureProgress(progress)
        }
        model.mouseInsideSurface = { [weak self] in
            self?.isMouseInsideInteractiveSurface() ?? false
        }

        model.surfaceStateDidChange = { [weak self] _ in
            self?.syncPanel()
        }
        model.surfaceGestureProgressDidChange = { [weak self] _, animated in
            self?.syncPanel(
                interactiveGesture: !animated,
                animationToken: animated ? .surfaceGesture : nil
            )
        }
        model.settingsDidChange = { [weak self] _ in
            self?.syncPanel()
        }
    }

    func show() {
        syncPanel()
    }

    func reposition() {
        syncPanel()
    }

    private func syncPanel(
        interactiveGesture: Bool = false,
        animationToken: NotchMotionToken? = nil
    ) {
        let preferredScreen = horizontalDragSession?.screen ?? geometryService.targetScreen(settings: model.settings)
        guard let screen = preferredScreen else { return }
        if placedScreen != screen {
            placedScreen = screen
            placedScreenDidChange?()
        }

        if !model.isVisible {
            cancelPendingFrameShrink()
            horizontalDragSession = nil
            panel.orderOut(nil)
            lastFrame = nil
            lastSyncedSurfaceState = model.surfaceState
            return
        }

        let geometry = geometryService.notchGeometry(on: screen)
        let activity = model.closedActivity
        let placement = NotchSurfaceLayout.placement(
            geometry: geometry,
            screenMaxY: Double(screen.frame.maxY),
            visibleFrameMaxY: Double(screen.visibleFrame.maxY)
        )
        geometryModel.update(geometry, isAnchoredToScreenTop: placement.isAnchoredToScreenTop)

        let transientEventKind = activeTransientEventKind()
        let growthAnchorX = growthAnchorX(on: screen, geometry: geometry)
        let baseFrame = geometryService.frame(
            for: model.surfaceState,
            settings: model.settings,
            on: screen,
            closedActivity: activity,
            selectedModule: model.selectedModule,
            transientEventKind: transientEventKind,
            anchoredAtX: growthAnchorX
        )
        let frame = gestureAdjustedFrame(baseFrame)
        logLayoutIfNeeded(state: model.surfaceState, activity: activity, geometry: geometry, frame: frame)
        let previousState = lastSyncedSurfaceState ?? model.surfaceState
        let stateChanged = previousState != model.surfaceState
        let currentFrame = lastFrame ?? panel.frame
        let isCollapsing = (isExpandedSurfaceState(previousState) && !isExpandedSurfaceState(model.surfaceState))
            || PanelFrameHoldPolicy.holdsFrame(
                from: previousState,
                to: model.surfaceState,
                currentWidth: Double(currentFrame.width),
                currentHeight: Double(currentFrame.height),
                targetWidth: Double(frame.width),
                targetHeight: Double(frame.height)
            )
        let isHoldingForCollapse = pendingFrameShrinkWorkItem != nil && !isExpandedSurfaceState(model.surfaceState)
        let isHorizontalDragging = horizontalDragSession?.isActive == true
        let shouldAnimate = !stateChanged
            && !interactiveGesture
            && panel.isVisible
            && lastFrame != nil
            && lastFrame != frame
            && animationToken != nil

        if !panel.isVisible {
            cancelPendingFrameShrink()
            panel.setFrame(frame, display: true)
            panel.orderFrontRegardless()
            lastFrame = frame
        } else if isHorizontalDragging {
            cancelPendingFrameShrink()
            panel.orderFrontRegardless()
            panel.setFrame(frame, display: true)
            lastFrame = frame
            lastAnimatedState = model.surfaceState
        } else if isCollapsing || isHoldingForCollapse {
            keepPanelFrameDuringCollapse(targetFrame: frame)
        } else {
            cancelPendingFrameShrink()
            panel.orderFrontRegardless()
            if shouldAnimate {
                setPanelFrame(frame, animated: true, animationToken: animationToken)
            } else {
                panel.setFrame(frame, display: true)
                lastAnimatedState = model.surfaceState
            }
            lastFrame = frame
        }

        lastSyncedSurfaceState = model.surfaceState
    }

    private var lastAnimatedState: NotchSurfaceState?

    private func keepPanelFrameDuringCollapse(targetFrame: NSRect) {
        panel.orderFrontRegardless()

        // Never smaller than the new target: a HUD that arrives while a
        // shrink is pending must not be cut by the frame being held.
        let heldFrame = (lastFrame ?? panel.frame).union(targetFrame)
        if panel.frame != heldFrame {
            panel.setFrame(heldFrame, display: true)
        }
        lastFrame = heldFrame
        schedulePanelShrink(to: targetFrame)
    }

    private func schedulePanelShrink(to targetFrame: NSRect) {
        cancelPendingFrameShrink()

        frameShrinkGeneration += 1
        let generation = frameShrinkGeneration
        let delay = panelShrinkDelay()
        let workItem = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                guard let self, self.frameShrinkGeneration == generation else { return }
                guard self.model.isVisible, !self.isExpandedSurfaceState(self.model.surfaceState) else { return }
                self.panel.setFrame(targetFrame, display: true)
                self.lastFrame = targetFrame
                self.lastAnimatedState = self.model.surfaceState
                self.pendingFrameShrinkWorkItem = nil
            }
        }

        pendingFrameShrinkWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
    }

    private func cancelPendingFrameShrink() {
        pendingFrameShrinkWorkItem?.cancel()
        pendingFrameShrinkWorkItem = nil
        frameShrinkGeneration += 1
    }

    private func panelShrinkDelay() -> TimeInterval {
        let timing = NotchMotionPolicy.timing(.surfaceClose)
        if NotchMotion.reduceMotion {
            return min(0.12, timing.duration)
        }
        return timing.duration + 0.05
    }

    private func isExpandedSurfaceState(_ state: NotchSurfaceState) -> Bool {
        state == .open || state == .pinned
    }

    private func setPanelFrame(_ frame: NSRect, animated: Bool, animationToken: NotchMotionToken? = nil) {
        guard animated, !NotchMotion.reduceMotion else {
            panel.setFrame(frame, display: true)
            lastAnimatedState = model.surfaceState
            return
        }

        // A resize within the same state (e.g. switching modules while open)
        // should feel snappier than the full open/close transition.
        let isSameStateResize = lastAnimatedState == model.surfaceState
        lastAnimatedState = model.surfaceState
        let timing = animationToken.map(NotchMotionPolicy.timing)
            ?? NotchMotionPolicy.surfaceTiming(
                to: model.surfaceState,
                isSameStateResize: isSameStateResize
            )

        NSAnimationContext.runAnimationGroup { context in
            context.duration = timing.duration
            context.timingFunction = NotchMotion.timingFunction(timing.token)
            context.allowsImplicitAnimation = true
            panel.animator().setFrame(frame, display: true)
        }
    }

    private func gestureAdjustedFrame(_ baseFrame: NSRect) -> NSRect {
        let pose = NotchGestureProgressPolicy.pose(
            surfaceState: model.surfaceState,
            progress: model.surfaceGestureProgress,
            reduceMotion: NotchMotion.reduceMotion
        )

        guard pose.windowWidthExpansion > 0 || pose.windowHeightExpansion > 0 else {
            return baseFrame
        }

        let width = baseFrame.width + CGFloat(pose.windowWidthExpansion * 2)
        let height = baseFrame.height + CGFloat(pose.windowHeightExpansion)
        return NSRect(
            x: (baseFrame.midX - width / 2).rounded(),
            y: (baseFrame.maxY - height).rounded(),
            width: width.rounded(),
            height: height.rounded()
        )
    }

    private func isMouseInsideInteractiveSurface() -> Bool {
        guard panel.isVisible else { return false }
        let mouseLocation = NSEvent.mouseLocation
        let currentFrame = mouseRetentionFrame(panel.frame)

        let preferredScreen = horizontalDragSession?.screen ?? geometryService.targetScreen(settings: model.settings)
        guard let screen = preferredScreen else {
            return currentFrame.contains(mouseLocation)
        }

        let geometry = geometryService.notchGeometry(on: screen)

        let targetFrame = geometryService
            .frame(
                for: model.surfaceState,
                settings: model.settings,
                on: screen,
                closedActivity: model.closedActivity,
                selectedModule: model.selectedModule,
                transientEventKind: activeTransientEventKind(),
                anchoredAtX: growthAnchorX(on: screen, geometry: geometry)
            )
        let retainedTargetFrame = mouseRetentionFrame(targetFrame)

        return currentFrame.contains(mouseLocation) || retainedTargetFrame.contains(mouseLocation)
    }

    private func mouseRetentionFrame(_ frame: NSRect) -> NSRect {
        guard !model.isExpanded else { return frame }
        return frame.insetBy(dx: -14, dy: -10)
    }

    private func isHorizontalDragEnabled() -> Bool {
        guard panel.isVisible, let screen = geometryService.targetScreen(settings: model.settings) else { return false }
        return !geometryService.notchGeometry(on: screen).hasNotch
    }

    private func handleHorizontalDrag(_ phase: NotchHorizontalDragPhase, location: CGPoint) {
        switch phase {
        case .began:
            beginHorizontalDrag(at: location)
        case .changed:
            updateHorizontalDrag(at: location)
        case .ended, .cancelled:
            finishHorizontalDrag()
        }
    }

    private func handleSurfaceDragHandle(_ phase: NotchSurfaceDragHandlePhase) {
        switch phase {
        case .began:
            panel.activateHorizontalDragFromHandle()
        case .ended:
            panel.cancelHorizontalDragFromHandle()
        }
    }

    private func beginHorizontalDrag(at location: CGPoint) {
        guard horizontalDragSession == nil, panel.isVisible else { return }
        guard let screen = geometryService.targetScreen(settings: model.settings) else { return }

        let geometry = geometryService.notchGeometry(on: screen)
        guard !geometry.hasNotch else { return }

        let anchorX = growthAnchorX(on: screen, geometry: geometry)
        horizontalDragSession = HorizontalDragSession(
            screen: screen,
            startMouseLocation: location,
            startAnchorX: anchorX,
            currentAnchorX: anchorX
        )
    }

    private func updateHorizontalDrag(at location: CGPoint) {
        guard var session = horizontalDragSession else { return }

        let deltaX = location.x - session.startMouseLocation.x
        let deltaY = location.y - session.startMouseLocation.y
        guard session.isActive || NonNotchedSurfaceDragPolicy.shouldActivate(
            deltaX: Double(deltaX),
            deltaY: Double(deltaY)
        ) else {
            return
        }

        session.currentAnchorX = CGFloat(
            NonNotchedSurfaceDragPolicy.clampedAnchorX(
                startAnchorX: Double(session.startAnchorX),
                dragDeltaX: Double(deltaX),
                screenMinX: Double(session.screen.frame.minX),
                screenWidth: Double(session.screen.frame.width),
                maximumSurfaceWidth: model.settings.dimensions.expandedWidth
            )
        )
        let didActivate = !session.isActive
        session.isActive = true
        horizontalDragSession = session

        if didActivate {
            cancelPendingFrameShrink()
            model.beginSurfaceRepositioning()
        }
        syncPanel()
    }

    private func finishHorizontalDrag() {
        guard let session = horizontalDragSession else { return }

        if session.isActive {
            let position = NonNotchedSurfaceDragPolicy.normalizedPosition(
                forAnchorX: Double(session.currentAnchorX),
                screenMinX: Double(session.screen.frame.minX),
                screenWidth: Double(session.screen.frame.width),
                maximumSurfaceWidth: model.settings.dimensions.expandedWidth
            )
            model.updateSettings { settings in
                settings.menuBarOverlayAnchorXRatio = position
            }
            model.endSurfaceRepositioning()
        }

        horizontalDragSession = nil
        syncPanel()
    }

    private func growthAnchorX(on screen: NSScreen, geometry: NotchGeometry) -> CGFloat {
        guard !geometry.hasNotch else {
            return geometryService.growthAnchorX(on: screen)
        }

        if let session = horizontalDragSession {
            return session.currentAnchorX
        }

        return CGFloat(
            NonNotchedSurfaceDragPolicy.anchorX(
                fromNormalizedPosition: model.settings.menuBarOverlayAnchorXRatio ?? 0.5,
                screenMinX: Double(screen.frame.minX),
                screenWidth: Double(screen.frame.width),
                maximumSurfaceWidth: model.settings.dimensions.expandedWidth
            )
        )
    }

    private func mediaSwipeAllowed() -> Bool {
        guard model.settings.mediaSwipeGesturesEnabled else { return false }

        let compactMediaActivity: Bool
        switch model.closedActivity {
        case .media, .mediaWithTimer:
            compactMediaActivity = model.surfaceState == .closed || model.surfaceState == .hoverPreview
        case .idle, .timer:
            compactMediaActivity = false
        }

        let expandedMediaModule = model.isExpanded && model.selectedModule == .media
        return compactMediaActivity || expandedMediaModule
    }

    private func activeTransientEventKind() -> TransientEventKind? {
        model.surfaceState == .transientEvent ? model.activeTransientEvent?.kind : nil
    }

    private func mediaSeekMode() -> Bool {
        model.settings.mediaSwipeGesturesEnabled && model.isExpanded && model.selectedModule == .media
    }

    private func handleScrollGesture(_ outcome: GestureOutcome) {
        switch outcome {
        case .mediaNext, .mediaPrevious, .mediaSeekForward, .mediaSeekBackward:
            guard model.media.track.isControllable else { return }
        default:
            break
        }
        switch outcome {
        case .swipeOpen:
            model.handle(.swipeOpen)
        case .swipeClose:
            model.handle(.swipeClose)
        case .mediaNext:
            performMediaGestureFeedback()
            model.performMediaAction(.next)
        case .mediaPrevious:
            performMediaGestureFeedback()
            model.performMediaAction(.previous)
        case .mediaSeekForward:
            guard canSendMediaSeek() else { return }
            performMediaGestureFeedback()
            model.seekMedia(by: 10)
        case .mediaSeekBackward:
            guard canSendMediaSeek() else { return }
            performMediaGestureFeedback()
            model.seekMedia(by: -10)
        }
    }

    private func handleScrollGestureProgress(_ progress: ScrollGestureProgress) {
        if progress.normalizedY == 0 {
            model.resetSurfaceGestureProgress(animated: true)
        } else {
            model.updateSurfaceGestureProgress(progress.normalizedY)
        }
    }

    private func performMediaGestureFeedback() {
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    private func canSendMediaSeek(now: Date = Date()) -> Bool {
        mediaSeekThrottle.shouldAccept(at: now)
    }

    private func logLayoutIfNeeded(
        state: NotchSurfaceState,
        activity: ClosedActivity,
        geometry: NotchGeometry,
        frame: NSRect
    ) {
        let signature = LayoutLogSignature(
            state: state.rawValue,
            activity: String(describing: activity.kind),
            hasNotch: geometry.hasNotch,
            notchWidth: rounded(geometry.notchWidth),
            notchHeight: rounded(geometry.notchHeight),
            frameX: rounded(frame.origin.x),
            frameY: rounded(frame.origin.y),
            frameWidth: rounded(frame.width),
            frameHeight: rounded(frame.height)
        )
        guard signature != lastLayoutLogSignature else { return }
        lastLayoutLogSignature = signature

        AppLog.layout.info(
            """
            Notch layout state=\(signature.state, privacy: .public) activity=\(signature.activity, privacy: .public) \
            hasNotch=\(signature.hasNotch, privacy: .public) notchWidth=\(signature.notchWidth, privacy: .public) \
            notchHeight=\(signature.notchHeight, privacy: .public) frameX=\(signature.frameX, privacy: .public) \
            frameY=\(signature.frameY, privacy: .public) frameWidth=\(signature.frameWidth, privacy: .public) \
            frameHeight=\(signature.frameHeight, privacy: .public)
            """
        )
    }

    private func rounded(_ value: CGFloat) -> Double {
        rounded(Double(value))
    }

    private func rounded(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }

    private struct LayoutLogSignature: Equatable {
        var state: String
        var activity: String
        var hasNotch: Bool
        var notchWidth: Double
        var notchHeight: Double
        var frameX: Double
        var frameY: Double
        var frameWidth: Double
        var frameHeight: Double
    }
}
