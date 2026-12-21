import AppKit
import NotchCommandCenterCore

/// One display's menu bar: where it is and where its icons sit.
struct MenuBarScreen: Equatable {
    var frame: CGRect
    var menuBarHeight: CGFloat
    /// The left edge of the area right of the notch; nil without a notch.
    var rightAreaMinX: CGFloat?

    @MainActor
    static func current() -> [MenuBarScreen] {
        let screens = NSScreen.screens
        return screens.enumerated().map { index, screen in
            // Without separate Spaces only the first screen has a menu bar.
            let hasMenuBar = index == 0 || NSScreen.screensHaveSeparateSpaces
            return MenuBarScreen(
                frame: screen.frame,
                menuBarHeight: hasMenuBar ? MenuBarRevealZone.barHeight(
                    frameMaxY: screen.frame.maxY,
                    visibleMaxY: screen.visibleFrame.maxY,
                    safeAreaTop: screen.safeAreaInsets.top,
                    statusBarThickness: NSStatusBar.system.thickness
                ) : 0,
                rightAreaMinX: screen.auxiliaryTopRightArea?.minX
            )
        }
    }
}

/// Tucks away the menu bar icons of apps the user did not keep, and shows
/// them while the pointer rests on the menu bar or after the shortcut.
@MainActor
final class MenuBarIconHider {
    private let visibility: MenuBarVisibilityRestricting
    private let ownBundleIdentifier: String
    private let ownPID: Int32
    private let clock: @MainActor () -> TimeInterval
    private let pointer: @MainActor () -> CGPoint
    private let windows: @MainActor () -> [MenuBarWindowInfo]
    private let screens: @MainActor () -> [MenuBarScreen]
    private let runningApps: @MainActor () -> [MenuBarRunningApp]
    private let startsTimer: Bool

    private var isEnabled = false
    private var state = MenuBarRevealState()
    /// The apps the user keeps.
    private var kept: [String] = []
    /// Those, their running helpers and Eave.
    private var allowed: [String] = []
    /// The list the menu bar is restricted to now.
    private var held: [String]?
    private var isRequesting = false
    /// A list the system refused; not asked again until the settings change.
    private var refused: [String]?
    private var timer: Timer?
    private var runningAppsObservation: NSKeyValueObservation?

    init(
        visibility: MenuBarVisibilityRestricting = MenuBarVisibility(),
        ownBundleIdentifier: String = Bundle.main.bundleIdentifier ?? "com.scorpio.NotchCommandCenter",
        ownPID: Int32 = ProcessInfo.processInfo.processIdentifier,
        clock: @escaping @MainActor () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
        pointer: @escaping @MainActor () -> CGPoint = { NSEvent.mouseLocation },
        windows: @escaping @MainActor () -> [MenuBarWindowInfo] = MenuBarIconHider.onScreenWindows,
        screens: @escaping @MainActor () -> [MenuBarScreen] = MenuBarScreen.current,
        runningApps: @escaping @MainActor () -> [MenuBarRunningApp] = MenuBarIconHider.runningApps,
        startsTimer: Bool = true
    ) {
        self.visibility = visibility
        self.ownBundleIdentifier = ownBundleIdentifier
        self.ownPID = ownPID
        self.clock = clock
        self.pointer = pointer
        self.windows = windows
        self.screens = screens
        self.runningApps = runningApps
        self.startsTimer = startsTimer
    }

    var isAvailable: Bool { visibility.isAvailable }

    func apply(_ settings: AppSettings) {
        let wantsOn = settings.menuBarHidingEnabled && visibility.isAvailable
        kept = settings.menuBarAlwaysShown
        let newAllowed = wantsOn ? makeAllowed() : []
        if newAllowed != allowed || wantsOn != isEnabled {
            refused = nil
        }
        allowed = newAllowed
        guard wantsOn else {
            if isEnabled || held != nil { stop() }
            return
        }
        if !isEnabled {
            isEnabled = true
            state = MenuBarRevealState()
            startTimer()
        }
        sync()
    }

    /// A kept app's icon may belong to a helper inside it, which can start
    /// after the app, or after Eave.
    func runningAppsChanged() {
        guard isEnabled else { return }
        let newAllowed = makeAllowed()
        guard newAllowed != allowed else { return }
        refused = nil
        allowed = newAllowed
        sync()
    }

    private func makeAllowed() -> [String] {
        var seen = Set<String>()
        return (MenuBarAllowList.make(kept: kept, running: runningApps()) + [ownBundleIdentifier])
            .filter { seen.insert($0).inserted }
    }

    /// Reads the pointer and moves between shown and tucked away.
    func tick() {
        guard isEnabled else { return }
        let point = pointer()
        let screens = screens()
        let inZone = screens.contains {
            MenuBarRevealZone.contains(point, screenFrame: $0.frame, menuBarHeight: $0.menuBarHeight, rightAreaMinX: $0.rightAreaMinX)
        }
        let inBar = screens.contains {
            MenuBarRevealZone.inMenuBar(point, screenFrame: $0.frame, menuBarHeight: $0.menuBarHeight)
        }
        // The window list is only read when it can change the answer.
        let menuOpen = state.isRevealed && !inBar && MenuBarMenuDetector.isMenuOpen(
            windows(),
            ownPID: ownPID,
            menuBarBottoms: MenuBarMenuDetector.menuBarBottoms(screens: screens.map { ($0.frame, $0.menuBarHeight) })
        )
        if state.update(now: clock(), inRevealZone: inZone, inMenuBar: inBar, menuOpen: menuOpen) {
            sync()
        }
    }

    func toggleReveal() {
        guard isEnabled else { return }
        state.toggle(now: clock())
        sync()
    }

    /// Brings every icon back and stops watching the pointer.
    func stop() {
        isEnabled = false
        state = MenuBarRevealState()
        timer?.invalidate()
        timer = nil
        runningAppsObservation = nil
        release()
    }

    private func sync() {
        guard isEnabled, !state.isRevealed else {
            release()
            return
        }
        guard held != allowed, !isRequesting, refused != allowed else { return }
        isRequesting = true
        let list = allowed
        visibility.restrict(allowing: list) { [weak self] result in
            guard let self else { return }
            self.isRequesting = false
            switch result {
            case .held:
                self.held = list
            case .refused:
                self.held = nil
                self.refused = list
            case .superseded:
                // Lifted while the system answered; that answer was undone.
                break
            }
            // Things may have moved on while the system answered.
            self.sync()
        }
    }

    /// Brings the icons back at once, also with a request still out: lifting
    /// overtakes it, so its answer cannot hide them again.
    private func release() {
        guard held != nil || isRequesting else { return }
        held = nil
        visibility.lift()
    }

    private func startTimer() {
        guard startsTimer, timer == nil else { return }
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = 0.03
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        // Launch notifications skip apps without a Dock icon; this does not.
        runningAppsObservation = NSWorkspace.shared.observe(\.runningApplications) { [weak self] _, _ in
            Task { @MainActor in self?.runningAppsChanged() }
        }
    }

    nonisolated static func runningApps() -> [MenuBarRunningApp] {
        NSWorkspace.shared.runningApplications.compactMap { app in
            guard let bundleIdentifier = app.bundleIdentifier, let path = app.bundleURL?.path else { return nil }
            return MenuBarRunningApp(bundleIdentifier: bundleIdentifier, bundlePath: path)
        }
    }

    /// Owner, level and frame of every window on screen; none of these needs
    /// screen recording permission.
    nonisolated static func onScreenWindows() -> [MenuBarWindowInfo] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return []
        }
        return list.compactMap { info in
            guard let pid = info[kCGWindowOwnerPID as String] as? Int32,
                  let layer = info[kCGWindowLayer as String] as? Int,
                  let boundsInfo = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsInfo)
            else { return nil }
            return MenuBarWindowInfo(ownerPID: pid, layer: layer, bounds: bounds)
        }
    }
}
