import AppKit
import NotchCommandCenterCore
import SwiftUI

/// A panel that accepts typing (for search) without activating the app, so
/// the app you were working in stays frontmost.
final class ClipboardSidebarPanel: NSPanel {
    var onResignKey: (() -> Void)?
    var onCancel: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// A sidebar opened by hovering has no focus, and AppKit spends the first
    /// click on giving it some. Taking focus first lets that click copy.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown, !isKeyWindow {
            makeKey()
        }
        super.sendEvent(event)
    }

    override func resignKey() {
        super.resignKey()
        onResignKey?()
    }

    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }
}

/// The thin tab left at the screen edge while the sidebar is tucked away.
private final class EdgeHandlePanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Shows the full clipboard history docked to the left or right edge of a
/// screen. Dragging its header moves it; it snaps to the nearer side.
///
/// With auto-hide on, the sidebar stays tucked against the edge with only a
/// small handle showing; hovering the handle slides it out and moving away
/// slides it back. The shortcut and the notch button open it either way.
@MainActor
final class ClipboardSidebarController {
    static let width: CGFloat = 360
    private static let margin: CGFloat = 8
    private static let handleSize = CGSize(width: 12, height: 116)
    /// How long the pointer must rest on the handle before the sidebar opens.
    private static let hoverOpenDelay: TimeInterval = 0.15

    private enum OpenReason {
        case hover
        case command
    }

    private let model: AppModel
    private let state = ClipboardSidebarState()
    private var panel: ClipboardSidebarPanel?
    private var handle: EdgeHandlePanel?
    private var autoHide: Bool
    private var edge: SidebarEdge
    private var displayID: UInt32?
    /// Pointer x minus the panel's x while the header is being dragged.
    private var dragOffset: CGFloat?
    private var openReason: OpenReason?
    private var hoverTimer: Timer?
    private var pointerLeftAt: Date?
    private var hasHovered = false
    private var pendingHoverOpen: DispatchWorkItem?

    var isShown: Bool { openReason != nil }

    init(model: AppModel) {
        self.model = model
        self.autoHide = model.settings.clipboardSidebarAutoHide
        self.edge = model.settings.clipboardSidebarEdge
        self.displayID = model.settings.clipboardSidebarDisplayID
        if autoHide {
            showHandle()
        }
    }

    func applySettings(_ settings: AppSettings) {
        if settings.clipboardSidebarEdge != edge || settings.clipboardSidebarDisplayID != displayID {
            edge = settings.clipboardSidebarEdge
            displayID = settings.clipboardSidebarDisplayID
            // The handle's shape is mirrored per side, so rebuild it.
            handle?.orderOut(nil)
            handle = nil
            if autoHide, !isShown {
                showHandle()
            }
            if dragOffset == nil {
                reposition()
            }
        }
        guard settings.clipboardSidebarAutoHide != autoHide else { return }
        autoHide = settings.clipboardSidebarAutoHide
        if autoHide, !isShown {
            showHandle()
        } else if !autoHide {
            handle?.orderOut(nil)
        }
    }

    /// Follows display changes so the handle stays on the edge.
    func reposition() {
        guard let screen = dockScreen() else { return }
        handle?.setFrame(Self.handleFrame(on: screen, edge: edge), display: true)
        if isShown, let panel {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = Self.reduceMotion ? 0 : 0.25
                panel.animator().setFrame(Self.frame(on: panel.screen ?? screen, edge: edge), display: true)
            }
        }
    }

    func toggle() {
        isShown ? hide() : show(.command)
    }

    private func show(_ reason: OpenReason) {
        pendingHoverOpen?.cancel()
        if let openReason {
            // Already out: a command upgrades a hover-open so it takes typing.
            if reason == .command, openReason == .hover {
                self.openReason = .command
                panel?.makeKey()
            }
            return
        }
        if model.isExpanded, !model.isPinned {
            model.handle(.swipeClose)
        }

        let panel = panel ?? makePanel()
        self.panel = panel
        let screen = reason == .hover ? (dockScreen() ?? Self.pointerScreen()) : Self.pointerScreen()
        guard let screen else { return }

        let target = Self.frame(on: screen, edge: edge)
        var start = target
        start.origin.x = offscreenX(on: screen)

        panel.setFrame(start, display: false)
        panel.alphaValue = 0
        if reason == .command {
            panel.makeKeyAndOrderFront(nil)
        } else {
            // Hovering must not take keyboard focus from the app in front;
            // clicking into the sidebar makes it key.
            panel.orderFrontRegardless()
        }
        openReason = reason
        // Open on the newest entries, whichever page was left showing.
        state.pageIndex = 0
        state.expandedGroups = []
        state.canPasteDirectly = PermissionCenter.canControlFrontmostApp
        hasHovered = reason == .hover
        pointerLeftAt = nil
        handle?.orderOut(nil)
        startHoverTracking()

        NSAnimationContext.runAnimationGroup { context in
            context.duration = Self.reduceMotion ? 0 : 0.28
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1)
            panel.animator().setFrame(target, display: true)
            panel.animator().alphaValue = 1
        }
    }

    func hide() {
        guard isShown, let panel else { return }
        ClipboardPreviewController.shared.hide()
        openReason = nil
        // Closed on purpose: next time it opens as usual.
        state.isKeptOpen = false
        state.cancelDrag()
        state.finishRenaming(in: model.clipboard)
        stopHoverTracking()
        var end = panel.frame
        if let screen = panel.screen ?? NSScreen.main {
            end.origin.x = offscreenX(on: screen)
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Self.reduceMotion ? 0 : 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().setFrame(end, display: true)
            panel.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            Task { @MainActor in
                guard let self, !self.isShown else { return }
                panel.orderOut(nil)
                if self.autoHide {
                    self.showHandle()
                }
            }
        }
    }

    /// Puts the sidebar away without its animation when it has keyboard focus,
    /// so keys go to the app in front. One kept open comes straight back
    /// without focus. Returns whether it had to.
    func releaseKeyboard() -> Bool {
        guard isShown, let panel, panel.isKeyWindow else { return false }
        state.cancelDrag()
        state.finishRenaming(in: model.clipboard)
        if state.isKeptOpen {
            panel.orderOut(nil)
            panel.orderFrontRegardless()
            return true
        }
        ClipboardPreviewController.shared.hide()
        openReason = nil
        stopHoverTracking()
        panel.orderOut(nil)
        if autoHide {
            showHandle()
        }
        return true
    }

    // MARK: Hover

    /// Polls the pointer while the sidebar is out. With auto-hide on, it
    /// slides back once the pointer has been over it and moved away, however
    /// it was opened (see `SidebarAutoHidePolicy`).
    private func startHoverTracking() {
        stopHoverTracking()
        guard autoHide else { return }
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.updateHover()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        hoverTimer = timer
    }

    private func stopHoverTracking() {
        hoverTimer?.invalidate()
        hoverTimer = nil
    }

    private func updateHover() {
        guard isShown, dragOffset == nil, let panel else { return }
        let mouse = NSEvent.mouseLocation
        // Include the gap out to the screen edge, where the handle sits, so a
        // pointer pushed against the edge still counts as on the sidebar.
        var zone = panel.frame.insetBy(dx: -6, dy: -6)
        if let screen = panel.screen {
            switch edge {
            case .right: zone.size.width = screen.frame.maxX - zone.minX
            case .left: zone = NSRect(x: screen.frame.minX, y: zone.minY, width: zone.maxX - screen.frame.minX, height: zone.height)
            }
        }
        if zone.contains(mouse) {
            hasHovered = true
            pointerLeftAt = nil
            return
        }
        guard hasHovered else { return }
        let leftAt = pointerLeftAt ?? Date()
        pointerLeftAt = leftAt
        if SidebarAutoHidePolicy.shouldClose(
            openedByHover: openReason == .hover,
            pointerHasVisited: hasHovered,
            awayFor: Date().timeIntervalSince(leftAt),
            isKeptOpen: state.isKeptOpen || state.isBusy
        ) {
            hide()
        }
    }

    private func handleHoverChanged(_ isHovering: Bool) {
        pendingHoverOpen?.cancel()
        guard isHovering, !isShown else { return }
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                self?.show(.hover)
            }
        }
        pendingHoverOpen = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.hoverOpenDelay, execute: work)
    }

    // MARK: Dragging

    /// Moves the sidebar with the pointer, then docks it to the nearer side
    /// of whichever screen it is dropped on and remembers that.
    private func handleDrag(_ phase: SidebarDragPhase) {
        guard isShown, let panel else { return }
        let mouse = NSEvent.mouseLocation
        switch phase {
        case .changed:
            if dragOffset == nil {
                dragOffset = mouse.x - panel.frame.minX
                ClipboardPreviewController.shared.hide()
                NSCursor.closedHand.set()
            }
            var frame = panel.frame
            frame.origin.x = mouse.x - (dragOffset ?? 0)
            panel.setFrame(frame, display: true)
        case .ended:
            guard dragOffset != nil else { return }
            dragOffset = nil
            NSCursor.openHand.set()
            guard let screen = Self.pointerScreen() else { return }
            let newEdge = SidebarEdge.nearest(
                pointerX: Double(mouse.x),
                screenMinX: Double(screen.frame.minX),
                screenMaxX: Double(screen.frame.maxX)
            )
            let newDisplay = Self.displayID(of: screen)
            edge = newEdge
            displayID = newDisplay
            hasHovered = true
            pointerLeftAt = nil
            NSAnimationContext.runAnimationGroup { context in
                context.duration = Self.reduceMotion ? 0 : 0.3
                context.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1)
                panel.animator().setFrame(Self.frame(on: screen, edge: newEdge), display: true)
            }
            // Rebuild the handle for the new side; applySettings sees no change.
            handle?.orderOut(nil)
            handle = nil
            model.updateSettings {
                $0.clipboardSidebarEdge = newEdge
                $0.clipboardSidebarDisplayID = newDisplay
            }
        }
    }

    // MARK: Windows

    private func showHandle() {
        guard let screen = dockScreen() else { return }
        let handle = handle ?? makeHandle()
        self.handle = handle
        handle.setFrame(Self.handleFrame(on: screen, edge: edge), display: true)
        handle.orderFrontRegardless()
    }

    private func makeHandle() -> EdgeHandlePanel {
        let handle = EdgeHandlePanel(
            contentRect: NSRect(origin: .zero, size: Self.handleSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        handle.isOpaque = false
        handle.backgroundColor = .clear
        handle.hasShadow = false
        handle.level = .statusBar
        handle.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        handle.hidesOnDeactivate = false
        handle.isMovable = false
        handle.animationBehavior = .none
        handle.isReleasedWhenClosed = false

        let view = ClipboardEdgeHandleView(
            edge: edge,
            onHover: { [weak self] hovering in self?.handleHoverChanged(hovering) },
            onClick: { [weak self] in self?.show(.hover) }
        )
        let host = NSHostingView(rootView: view)
        host.sizingOptions = []
        handle.contentView = host
        return handle
    }

    private func makePanel() -> ClipboardSidebarPanel {
        let panel = ClipboardSidebarPanel(
            contentRect: NSRect(x: 0, y: 0, width: Self.width, height: 600),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.animationBehavior = .none
        panel.isReleasedWhenClosed = false
        panel.onCancel = { [weak self] in
            Task { @MainActor in self?.hide() }
        }
        panel.onResignKey = { [weak self] in
            Task { @MainActor in
                guard let self, let panel = self.panel else { return }
                if SidebarAutoHidePolicy.shouldCloseOnFocusLoss(
                    pointerIsInside: panel.frame.contains(NSEvent.mouseLocation),
                    isKeptOpen: self.state.isKeptOpen
                ) {
                    self.hide()
                }
            }
        }

        let root = ClipboardSidebarView(
            model: model,
            state: state,
            close: { [weak self] in self?.hide() },
            drag: { [weak self] phase in self?.handleDrag(phase) }
        )
        .refreshesOnLanguageChange(model)
        let host = NSHostingView(rootView: root)
        host.sizingOptions = []
        panel.contentView = host
        return panel
    }

    // MARK: Geometry

    private static var reduceMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    /// The screen the sidebar was docked on, else the one with the menu bar.
    private func dockScreen() -> NSScreen? {
        if let displayID, let screen = NSScreen.screens.first(where: { Self.displayID(of: $0) == displayID }) {
            return screen
        }
        return NSScreen.screens.first ?? NSScreen.main
    }

    private static func displayID(of screen: NSScreen) -> UInt32? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }

    /// Just past the docked edge, where the sidebar slides in from.
    private func offscreenX(on screen: NSScreen) -> CGFloat {
        edge == .right ? screen.frame.maxX + 1 : screen.frame.minX - Self.width - 1
    }

    private static func pointerScreen() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
    }

    private static func frame(on screen: NSScreen, edge: SidebarEdge) -> NSRect {
        let visible = screen.visibleFrame
        return NSRect(
            x: edge == .right ? visible.maxX - width - margin : visible.minX + margin,
            y: visible.minY + margin,
            width: width,
            height: visible.height - margin * 2
        )
    }

    private static func handleFrame(on screen: NSScreen, edge: SidebarEdge) -> NSRect {
        let visible = screen.visibleFrame
        return NSRect(
            x: edge == .right ? screen.frame.maxX - handleSize.width : screen.frame.minX,
            y: visible.midY - handleSize.height / 2,
            width: handleSize.width,
            height: handleSize.height
        )
    }
}

/// The sliver of sidebar left showing at the screen edge.
private struct ClipboardEdgeHandleView: View {
    let edge: SidebarEdge
    let onHover: (Bool) -> Void
    let onClick: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 0) {
            Spacer(minLength: 0)
            UnevenRoundedRectangle(
                topLeadingRadius: 5,
                bottomLeadingRadius: 5,
                bottomTrailingRadius: 0,
                topTrailingRadius: 0,
                style: .continuous
            )
            .fill(Color.black.opacity(0.85))
            .overlay(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(FeatureID.clipboard.tint.opacity(isHovered ? 1 : 0.7))
                    .frame(width: 2.5)
                    .padding(.vertical, 14)
                    .padding(.leading, 2)
            }
            .overlay(
                UnevenRoundedRectangle(
                    topLeadingRadius: 5,
                    bottomLeadingRadius: 5,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: 0,
                    style: .continuous
                )
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
            )
            .frame(width: isHovered ? 12 : 7)
        }
        // Drawn for the right edge; mirrored when docked on the left.
        .scaleEffect(x: edge == .left ? -1 : 1, y: 1)
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovered = hovering
            onHover(hovering)
        }
        .onTapGesture(perform: onClick)
        .animation(.easeOut(duration: 0.15), value: isHovered)
        .help(L10n.text(.clipboardAllHistory))
    }
}
