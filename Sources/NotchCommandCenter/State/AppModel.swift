import AppKit
import Foundation
import NotchCommandCenterCore
import Observation

/// Owns the notch surface (state machine, hover and interaction leases,
/// settings, selected module) and coordinates the per-feature stores.
/// Feature data lives in the stores so a view is only invalidated by the
/// properties it actually reads.
@MainActor
@Observable
final class AppModel {
    private(set) var surfaceState: NotchSurfaceState
    private(set) var activeTransientEvent: TransientEvent?
    private(set) var surfaceGestureProgress: Double = 0
    var selectedModule: FeatureID {
        didSet {
            guard oldValue != selectedModule else { return }
            let order = FeatureID.allCases
            let oldIndex = order.firstIndex(of: oldValue) ?? 0
            let newIndex = order.firstIndex(of: selectedModule) ?? oldIndex
            moduleSwitchIsForward = newIndex >= oldIndex
            guard isExpanded else { return }
            surfaceStateDidChange?(surfaceState)
        }
    }

    /// Whether the latest module switch moved toward a later tab. Set together
    /// with `selectedModule` so the switch transition reads the direction of
    /// the switch being rendered, not the previous one.
    private(set) var moduleSwitchIsForward = true

    /// macOS keeps the menu bar icon off although Settings shows it.
    var isMenuBarIconBlocked = false
    /// Whether this macOS lets Eave tuck away other apps' menu bar icons.
    var menuBarHidingAvailable = false

    private(set) var settings: AppSettings {
        didSet {
            // Before observers re-render, so they read the new language.
            ProductLanguage.setOverride(settings.languagePreference.language)
            settingsStore.save(settings)
            clipboard.policy = ClipboardRecordingPolicy(settings: settings)
            settingsDidChange?(settings)
        }
    }

    let media = MediaFeature()
    let timer = TimerFeature()
    let today = TodayFeature()
    let stats = StatsFeature()
    let diagnostics = DiagnosticsFeature()
    let updates = UpdateFeature()
    let clipboard: ClipboardFeature
    let fileShelf: FileShelfFeature
    let colorPicker: ColorPickerFeature

    @ObservationIgnored var surfaceStateDidChange: ((NotchSurfaceState) -> Void)?
    @ObservationIgnored var surfaceGestureProgressDidChange: ((Double, Bool) -> Void)?
    @ObservationIgnored var settingsDidChange: ((AppSettings) -> Void)?
    @ObservationIgnored var moduleRefreshRequested: ((FeatureID) -> Void)?
    @ObservationIgnored var mediaActionRequested: ((MediaAction) -> Void)?
    /// Asks for the lyrics of a song, with the bundle of the app playing it.
    @ObservationIgnored var lyricsRequested: ((LyricsQuery, String?) -> Void)?
    @ObservationIgnored var lyricsCancelled: (() -> Void)?
    @ObservationIgnored var systemVolumeSetRequested: ((Double) -> Void)?
    @ObservationIgnored var settingsRequested: (() -> Void)?
    @ObservationIgnored var clipboardSidebarToggleRequested: (() -> Void)?
    @ObservationIgnored var calendarMonthRequested: ((Date) -> Void)?
    /// Global shortcuts are paused while a shortcut field is recording, so
    /// pressing the current combination records it instead of firing it.
    @ObservationIgnored var shortcutRecordingDidChange: ((Bool) -> Void)?
    @ObservationIgnored var mouseInsideSurface: (() -> Bool)?

    @ObservationIgnored private var stateMachine: NotchStateMachine
    private let settingsStore: SettingsStoring
    @ObservationIgnored private var transientEventCenter: TransientEventCenter!
    @ObservationIgnored private var hoverOpenWorkItem: DispatchWorkItem?
    @ObservationIgnored private var hoverCloseWorkItem: DispatchWorkItem?
    @ObservationIgnored private var interactionLeases = Set<UUID>()
    @ObservationIgnored private var scrubbingInteractionLease: UUID?
    @ObservationIgnored private var isSurfaceRepositioning = false
    @ObservationIgnored private var lastClosedActivityKind: ClosedActivityKind = .idle

    init(
        settingsStore: SettingsStoring,
        clipboardStore: ClipboardStoring,
        fileShelfStore: FileShelfStoring,
        colorHistoryStore: ColorHistoryStoring,
        pasteboard: NSPasteboard = .general
    ) {
        let settings = settingsStore.load()
        ProductLanguage.setOverride(settings.languagePreference.language)
        let clipboard = ClipboardFeature(
            store: clipboardStore,
            policy: ClipboardRecordingPolicy(settings: settings),
            diagnostics: diagnostics,
            pasteboard: pasteboard
        )
        self.settingsStore = settingsStore
        self.settings = settings
        self.clipboard = clipboard
        self.fileShelf = FileShelfFeature(store: fileShelfStore)
        self.colorPicker = ColorPickerFeature(store: colorHistoryStore, clipboard: clipboard)
        self.stateMachine = NotchStateMachine(initialState: .closed)
        self.surfaceState = .closed
        self.activeTransientEvent = nil
        self.selectedModule = FeatureID.allCases.first(where: { settings.isEnabled($0) }) ?? .media
        self.transientEventCenter = TransientEventCenter(
            isExpanded: { [weak self] in self?.isExpanded ?? true },
            currentState: { [weak self] in self?.surfaceState ?? .hidden },
            setActiveEvent: { [weak self] event in self?.activeTransientEvent = event },
            applyEvent: { [weak self] event in self?.apply(event) }
        )
    }

    var isExpanded: Bool {
        switch surfaceState {
        case .open, .pinned:
            return true
        case .hidden, .closed, .hoverPreview, .transientEvent:
            return false
        }
    }

    var isVisible: Bool {
        surfaceState != .hidden
    }

    var isPinned: Bool {
        surfaceState == .pinned
    }

    var closedActivity: ClosedActivity {
        ClosedActivity.derive(
            mediaEnabled: settings.isEnabled(.media),
            track: media.track,
            timerEnabled: settings.isEnabled(.timer),
            timerRunning: timer.isRunning,
            remaining: TimeInterval(timer.remainingSeconds)
        )
    }

    // MARK: - Surface

    func handle(_ event: NotchEvent) {
        cancelHoverWork()
        apply(event)
    }

    func beginSurfaceRepositioning() {
        guard !isSurfaceRepositioning else { return }
        isSurfaceRepositioning = true
        cancelHoverWork()
        apply(.swipeClose)
    }

    func endSurfaceRepositioning() {
        isSurfaceRepositioning = false
    }

    func updateSurfaceGestureProgress(_ progress: Double) {
        let clamped = min(1, max(-1, progress))
        guard abs(surfaceGestureProgress - clamped) > 0.001 else { return }
        surfaceGestureProgress = clamped
        surfaceGestureProgressDidChange?(clamped, false)
    }

    func resetSurfaceGestureProgress(animated: Bool = true) {
        guard surfaceGestureProgress != 0 else { return }
        surfaceGestureProgress = 0
        surfaceGestureProgressDidChange?(0, animated)
    }

    func mouseEnteredSurface() {
        hoverCloseWorkItem?.cancel()
        hoverCloseWorkItem = nil
        guard !isSurfaceRepositioning else { return }
        guard !isExpanded else {
            hoverOpenWorkItem?.cancel()
            hoverOpenWorkItem = nil
            return
        }
        guard surfaceState != .transientEvent else {
            return
        }
        if let hoverOpenWorkItem, !hoverOpenWorkItem.isCancelled {
            return
        }

        hoverOpenWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.hoverOpenWorkItem = nil
                self.apply(.moduleRequestedOpen)
            }
        }
        hoverOpenWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + settings.hoverOpenDelay, execute: workItem)
    }

    func mouseExitedSurface() {
        hoverOpenWorkItem?.cancel()
        hoverOpenWorkItem = nil
        guard !isPinned else { return }
        guard interactionLeases.isEmpty else { return }
        if let hoverCloseWorkItem, !hoverCloseWorkItem.isCancelled {
            return
        }

        let workItem = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.hoverCloseWorkItem = nil
                guard self.interactionLeases.isEmpty else { return }
                guard !self.isMouseInsideSurface() else { return }
                self.apply(.mouseExitedSurface)
            }
        }
        hoverCloseWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + settings.hoverCloseDelay, execute: workItem)
    }

    @discardableResult
    func beginInteractionLease() -> UUID {
        hoverCloseWorkItem?.cancel()
        hoverCloseWorkItem = nil
        let token = UUID()
        interactionLeases.insert(token)
        return token
    }

    func endInteractionLease(_ token: UUID) {
        interactionLeases.remove(token)
        guard interactionLeases.isEmpty, !isMouseInsideSurface(), !isPinned else { return }
        mouseExitedSurface()
    }

    func selectModule(_ module: FeatureID) {
        guard selectedModule != module else { return }
        let lease = beginInteractionLease()
        selectedModule = module
        requestRefresh(module)
        releaseInteractionLease(lease, after: 0.45)
    }

    func togglePinned() {
        apply(.clickPin)
    }

    func requestRefresh(_ feature: FeatureID) {
        moduleRefreshRequested?(feature)
    }

    func postTransientEvent(_ event: TransientEvent) {
        let family = String(describing: event.kind.family)
        guard settings.isHudEnabled(for: event.kind) else {
            AppLog.hud.info("HUD event ignored by settings family=\(family, privacy: .public)")
            return
        }
        AppLog.hud.info("HUD event accepted by settings family=\(family, privacy: .public)")
        transientEventCenter.post(event)
    }

    // MARK: - Settings

    func updateSettings(_ update: (inout AppSettings) -> Void) {
        let lyricsWereEnabled = settings.lyricsEnabled
        var copy = settings
        update(&copy)
        copy = copy.normalizedForNotchSurface()
        settings = copy

        if lyricsWereEnabled, !settings.lyricsEnabled {
            media.clearLyrics()
            lyricsCancelled?()
        } else if !lyricsWereEnabled, settings.lyricsEnabled {
            syncLyricsRequest()
        }

        if !settings.shouldKeepActiveHudEvent(activeTransientEvent) {
            transientEventCenter.clearAndCloseSurfaceIfNeeded()
        }

        if !settings.isEnabled(selectedModule) {
            selectedModule = FeatureID.allCases.first(where: { settings.isEnabled($0) }) ?? .media
        }
        notifyClosedActivityChangeIfNeeded()
    }

    /// Shows the login item as macOS has it, so the toggle never claims a
    /// registration that does not exist.
    func syncLaunchAtLogin(registered: Bool) {
        guard settings.launchAtLogin != registered else { return }
        updateSettings { $0.launchAtLogin = registered }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        let result = LaunchAtLoginController.setEnabled(enabled)
        updateSettings { settings in
            settings.launchAtLogin = result
        }
    }

    func completeOnboarding() {
        updateSettings { settings in
            settings.hasCompletedOnboarding = true
        }
    }

    func openSettings() {
        settingsRequested?()
    }

    func toggleClipboardSidebar() {
        clipboardSidebarToggleRequested?()
    }

    // MARK: Calendar

    func showCalendarMonth(offset: Int) {
        today.showMonth(offset: offset)
        loadDisplayedCalendarMonth()
    }

    func selectCalendarDay(_ day: Date) {
        let previousMonth = today.displayedMonth
        today.select(day: day)
        if today.displayedMonth != previousMonth || today.monthEventsLoadedFor == nil {
            loadDisplayedCalendarMonth()
        }
    }

    func returnCalendarToToday() {
        let previousMonth = today.displayedMonth
        today.returnToToday()
        if today.displayedMonth != previousMonth {
            loadDisplayedCalendarMonth()
        }
    }

    func loadDisplayedCalendarMonth() {
        calendarMonthRequested?(today.displayedMonth)
    }

    func setRecordingShortcut(_ isRecording: Bool) {
        shortcutRecordingDidChange?(isRecording)
    }

    func checkForUpdates() {
        updates.check(feedURL: settings.resolvedUpdateFeedURL)
    }

    func exportDiagnostics() {
        let exporter = DiagnosticsExporter()
        _ = exporter.export(report: diagnostics.report, settings: settings)
    }

    // MARK: - Media

    func updateMedia(_ track: MediaTrack) {
        if let announcementTrack = media.update(track), settings.hudMediaEnabled {
            postTransientEvent(.media(announcementTrack))
        }
        syncLyricsRequest()
        notifyClosedActivityChangeIfNeeded()
    }

    /// Asks for lyrics only when the song itself changed, not on every
    /// position or state update.
    private func syncLyricsRequest() {
        guard settings.lyricsEnabled else { return }
        let query = LyricsQueryCleaner.query(for: media.track)
        guard query?.cacheKey != media.lyricsKey else { return }
        media.beginLyrics(forKey: query?.cacheKey)
        if let query {
            lyricsRequested?(query, media.track.sourceBundleIdentifier)
        } else {
            lyricsCancelled?()
        }
    }

    func updateMedia(_ track: MediaTrack, sources: [MediaTrack]) {
        media.updateSources(sources)
        updateMedia(track)
    }

    /// Shows and controls `key`'s app until another is picked. The last
    /// known track for it appears at once; a refresh follows.
    func selectMediaSource(_ key: String) {
        media.pinSource(key)
        if let track = media.sources.first(where: { MediaSourceSelection.key(of: $0) == key }) {
            media.update(track)
            syncLyricsRequest()
            notifyClosedActivityChangeIfNeeded()
        }
        moduleRefreshRequested?(.media)
    }

    /// Switches to the next (+1) or previous (-1) playing app.
    func stepMediaSource(by offset: Int) {
        guard let key = MediaSourceSelection.step(from: media.currentSourceKey, in: media.sources, by: offset) else { return }
        selectMediaSource(key)
    }

    func setScrubbing(_ isScrubbing: Bool) {
        media.setScrubbing(isScrubbing)
        if isScrubbing {
            if scrubbingInteractionLease == nil {
                scrubbingInteractionLease = beginInteractionLease()
            }
        } else if let lease = scrubbingInteractionLease {
            scrubbingInteractionLease = nil
            endInteractionLease(lease)
        }
    }

    func seekMedia(to position: TimeInterval) {
        let track = media.track
        guard track.duration > 0 else { return }
        guard track.isControllable else {
            // Another app took over while the bar was being dragged.
            setScrubbing(false)
            return
        }
        let target = MediaSeekPlanner.targetPosition(
            progress: position / track.duration,
            duration: track.duration
        )
        media.previewPosition(target)
        setScrubbing(false)
        performMediaAction(.seek(to: target))
    }

    func seekMedia(by delta: TimeInterval) {
        let track = media.track
        guard track.duration > 0 else { return }
        let target = MediaSeekPlanner.targetPosition(
            current: track.position,
            duration: track.duration,
            delta: delta
        )
        seekMedia(to: target)
    }

    func performMediaAction(_ action: MediaAction) {
        // macOS would hand it to the app that holds Now Playing instead.
        guard media.track.isControllable else { return }
        let lease = beginInteractionLease()
        releaseInteractionLease(lease, after: 0.35)
        if let mediaActionRequested {
            mediaActionRequested(action)
            return
        }

        let preference = settings.mediaProviderPreference
        DispatchQueue.global(qos: .userInitiated).async {
            let provider = NowPlayingMediaProvider()
            provider.perform(action, preference: preference)
            let track = provider.currentTrack(preference: preference)
            Task { @MainActor in
                self.updateMedia(track)
            }
        }
    }

    func setSystemVolume(_ level: Double) {
        guard media.systemVolume.isAvailable else { return }
        let normalizedLevel = VolumeLevelPlanner.clamp(level)
        media.updateSystemVolume(SystemVolumeSnapshot(level: normalizedLevel, muted: false))
        systemVolumeSetRequested?(normalizedLevel)
    }

    // MARK: - Timer

    func startTimer(duration: TimeInterval) {
        timer.start(duration: duration)
        notifyClosedActivityChangeIfNeeded()
    }

    func cancelTimer() {
        timer.cancel()
        notifyClosedActivityChangeIfNeeded()
    }

    func toggleTimerPause() {
        timer.isPaused ? timer.resume() : timer.pause()
        notifyClosedActivityChangeIfNeeded()
    }

    func addTimerTime(minutes: Int) {
        timer.add(TimeInterval(minutes * 60))
        notifyClosedActivityChangeIfNeeded()
    }

    func setTimerRemaining(minutes: Int) {
        timer.setRemaining(TimeInterval(minutes * 60))
        notifyClosedActivityChangeIfNeeded()
    }

    @discardableResult
    func tickTimer() -> CountdownTimerTickResult {
        let result = timer.tick()
        notifyClosedActivityChangeIfNeeded()
        return result
    }

    // MARK: - File drop

    @discardableResult
    func prepareForFileDrop() -> Bool {
        guard settings.isEnabled(.fileShelf) else { return false }
        cancelHoverWork()
        if selectedModule != .fileShelf {
            selectedModule = .fileShelf
        }
        apply(.fileDragEntered)
        return true
    }

    @discardableResult
    func acceptFileDropURLs(_ urls: [URL]) -> Bool {
        guard !urls.isEmpty, prepareForFileDrop() else { return false }
        fileShelf.add(urls)
        return true
    }

    // MARK: - Private

    private func apply(_ event: NotchEvent) {
        let newState = stateMachine.handle(event)
        guard newState != surfaceState else { return }
        let wasExpanded = isExpanded
        if surfaceGestureProgress != 0 {
            surfaceGestureProgress = 0
        }
        surfaceState = newState
        surfaceStateDidChange?(newState)
        if !wasExpanded, isExpanded {
            requestRefresh(selectedModule)
        }
    }

    private func cancelHoverWork() {
        hoverOpenWorkItem?.cancel()
        hoverCloseWorkItem?.cancel()
        hoverOpenWorkItem = nil
        hoverCloseWorkItem = nil
    }

    private func releaseInteractionLease(_ token: UUID, after delay: TimeInterval) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            Task { @MainActor in
                self?.endInteractionLease(token)
            }
        }
    }

    private func isMouseInsideSurface() -> Bool {
        mouseInsideSurface?() ?? false
    }

    private func notifyClosedActivityChangeIfNeeded() {
        let currentKind = closedActivity.kind
        guard lastClosedActivityKind != currentKind else { return }
        lastClosedActivityKind = currentKind
        surfaceStateDidChange?(surfaceState)
    }
}

/// Deep links into System Settings used by permission prompts.
enum SystemSettingsLink: String {
    case calendarPrivacy = "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars"
    case automationPrivacy = "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"
    case locationPrivacy = "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices"
    case menuBar = "x-apple.systempreferences:com.apple.ControlCenter-Settings.extension"
    case sound = "x-apple.systempreferences:com.apple.Sound-Settings.extension"

    @MainActor
    func open() {
        guard let url = URL(string: rawValue) else { return }
        NSWorkspace.shared.open(url)
    }
}
