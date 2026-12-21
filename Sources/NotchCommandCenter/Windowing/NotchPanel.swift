import AppKit
import NotchCommandCenterCore

struct NotchScrollGestureContext {
    var gesturesEnabled: Bool
    var mediaSwipeAllowed: Bool
    var mediaSeekMode: Bool = false
}

enum NotchHorizontalDragPhase {
    case began
    case changed
    case ended
    case cancelled
}

enum NotchSurfaceDragHandlePhase {
    case began
    case ended
}

final class NotchPanel: NSPanel {
    var scrollGestureContext: (() -> NotchScrollGestureContext)?
    var scrollGestureHandler: ((GestureOutcome) -> Void)?
    var scrollGestureProgressHandler: ((ScrollGestureProgress) -> Void)?
    var horizontalDragEnabled: (() -> Bool)?
    var horizontalDragHandler: ((NotchHorizontalDragPhase, CGPoint) -> Void)?
    private var scrollGestureRecognizer = ScrollGestureRecognizer()
    private var horizontalDragStartLocation: NSPoint?
    private var isHorizontalDragActive = false
    private var isHorizontalDragHandleArmed = false
    private var globalHorizontalDragMonitor: Any?

    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 210, height: 34),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        hidesOnDeactivate = false
        isMovable = false
        ignoresMouseEvents = false
        animationBehavior = .none
        installGlobalHorizontalDragMonitor()
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        guard let event = processHorizontalDragEvent(event) else { return }
        super.sendEvent(event)
    }

    override func scrollWheel(with event: NSEvent) {
        let context = scrollGestureContext?() ?? NotchScrollGestureContext(
            gesturesEnabled: true,
            mediaSwipeAllowed: false
        )

        guard context.gesturesEnabled || context.mediaSwipeAllowed else {
            super.scrollWheel(with: event)
            return
        }

        guard let result = scrollGestureRecognizer.updateWithProgress(
            deltaX: event.scrollingDeltaX,
            deltaY: event.scrollingDeltaY,
            phase: scrollPhase(from: event),
            mediaSwipeAllowed: context.mediaSwipeAllowed,
            verticalSwipeAllowed: context.gesturesEnabled,
            seekMode: context.mediaSeekMode
        ) else {
            super.scrollWheel(with: event)
            return
        }

        guard case .outcome(let outcome) = result else {
            if case .progress(let progress) = result {
                scrollGestureProgressHandler?(progress)
            }
            return
        }

        switch outcome {
        case .swipeOpen, .swipeClose:
            guard context.gesturesEnabled else {
                super.scrollWheel(with: event)
                return
            }
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            scrollGestureHandler?(outcome)
        case .mediaNext, .mediaPrevious, .mediaSeekForward, .mediaSeekBackward:
            scrollGestureHandler?(outcome)
        }
    }

    func armHorizontalDragFromHandle(at location: NSPoint = NSEvent.mouseLocation) {
        guard horizontalDragEnabled?() == true else { return }

        if horizontalDragStartLocation == nil {
            horizontalDragStartLocation = location
            isHorizontalDragActive = false
            horizontalDragHandler?(.began, location)
        }
        isHorizontalDragHandleArmed = true
    }

    func activateHorizontalDragFromHandle(at location: NSPoint = NSEvent.mouseLocation) {
        armHorizontalDragFromHandle(at: location)
        guard horizontalDragStartLocation != nil, !isHorizontalDragActive else { return }
        isHorizontalDragActive = true
        horizontalDragHandler?(.changed, location)
    }

    func cancelHorizontalDragFromHandle() {
        guard horizontalDragStartLocation != nil, !isHorizontalDragActive else { return }
        horizontalDragStartLocation = nil
        isHorizontalDragHandleArmed = false
        horizontalDragHandler?(.cancelled, NSEvent.mouseLocation)
    }

    private func scrollPhase(from event: NSEvent) -> ScrollGesturePhase {
        if event.phase.contains(.began) {
            return .began
        }
        if event.phase.contains(.ended) {
            return .ended
        }
        if event.phase.contains(.cancelled) {
            return .cancelled
        }
        if event.momentumPhase.contains(.ended) {
            return .ended
        }
        if event.momentumPhase.contains(.cancelled) {
            return .cancelled
        }
        return .changed
    }

    private func processHorizontalDragEvent(_ event: NSEvent) -> NSEvent? {
        let mayBegin = event.window === self && canBeginHorizontalDrag(at: event.locationInWindow)
        let shouldConsume = handleHorizontalDragEvent(
            type: event.type,
            location: NSEvent.mouseLocation,
            mayBegin: mayBegin
        )
        return shouldConsume ? nil : event
    }

    private func installGlobalHorizontalDragMonitor() {
        globalHorizontalDragMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        ) { [weak self] event in
            let type = event.type
            let location = NSEvent.mouseLocation
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.handleHorizontalDragEvent(
                    type: type,
                    location: location,
                    mayBegin: self.canBeginHorizontalDrag(atScreen: location)
                )
            }
        }
    }

    @discardableResult
    private func handleHorizontalDragEvent(
        type: NSEvent.EventType,
        location: CGPoint,
        mayBegin: Bool
    ) -> Bool {
        switch type {
        case .leftMouseDown:
            guard horizontalDragStartLocation == nil, mayBegin else { return false }
            horizontalDragStartLocation = location
            isHorizontalDragActive = false
            isHorizontalDragHandleArmed = false
            horizontalDragHandler?(.began, location)
            return false

        case .leftMouseDragged:
            guard let start = horizontalDragStartLocation else { return false }
            let deltaX = location.x - start.x
            let deltaY = location.y - start.y
            guard isHorizontalDragActive || isHorizontalDragHandleArmed || NonNotchedSurfaceDragPolicy.shouldActivate(
                deltaX: Double(deltaX),
                deltaY: Double(deltaY)
            ) else {
                return false
            }

            isHorizontalDragActive = true
            horizontalDragHandler?(.changed, location)
            return true

        case .leftMouseUp:
            guard horizontalDragStartLocation != nil else { return false }
            let wasActive = isHorizontalDragActive
            defer {
                horizontalDragStartLocation = nil
                isHorizontalDragActive = false
                isHorizontalDragHandleArmed = false
            }
            horizontalDragHandler?(wasActive ? .ended : .cancelled, location)
            return wasActive

        default:
            return false
        }
    }

    private func canBeginHorizontalDrag(at location: NSPoint) -> Bool {
        guard horizontalDragEnabled?() == true, let contentView else { return false }
        let point = contentView.convert(location, from: nil)
        let topBoundary = contentView.bounds.maxY - CGFloat(NonNotchedSurfaceDragPolicy.topGrabHeight)
        return point.y >= topBoundary
    }

    private func canBeginHorizontalDrag(atScreen location: NSPoint) -> Bool {
        guard frame.contains(location) else { return false }
        return canBeginHorizontalDrag(at: convertPoint(fromScreen: location))
    }

}
