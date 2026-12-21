import AppKit
import NotchCommandCenterCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel?
    private var notchWindowHost: NotchWindowHost?
    private var menuBarController: MenuBarController?
    private var settingsWindowController: SettingsWindowController?
    private var onboardingWindowController: OnboardingWindowController?
    private var displayObserver: DisplayChangeObserver?
    private var workspaceEventObserver: WorkspaceEventObserver?
    private var hotKeyController: HotKeyController?
    private var clipboardHotKeyController: HotKeyController?
    private var quickPasteHotKeys: [Int: HotKeyController] = [:]
    private var groupHotKeyController: HotKeyController?
    private var menuBarHotKeyController: HotKeyController?
    private var menuBarIconHider: MenuBarIconHider?
    private var quickPaster: ClipboardQuickPaster?
    private var clipboardSidebarController: ClipboardSidebarController?
    private var menuBarLyricsController: MenuBarLyricsController?
    private var registeredShortcuts: (main: ShortcutMapping, sidebar: ShortcutMapping?, group: ShortcutMapping?, menuBar: ShortcutMapping?)?
    private var clipboardMonitor: ClipboardMonitor?
    private var volumeChangeObserver: VolumeChangeObserver?
    private var brightnessChangeObserver: BrightnessChangeObserver?
    private var powerSourceObserver: PowerSourceObserver?
    private var bluetoothDeviceObserver: BluetoothDeviceObserver?
    private var refreshTimer: Timer?
    private var mediaRefreshTick = 0
    private let lyricsService = LyricsService(
        sources: [NetEaseLyricsSource(), QQMusicLyricsSource(), LRCLIBLyricsSource()],
        cache: LyricsCacheStore(directory: LyricsCacheStore.defaultDirectory)
    )
    private var isRefreshingMedia = false
    private var isMediaRefreshPending = false
    private var isRefreshingBluetooth = false
    private var mediaNotificationRefreshWorkItem: DispatchWorkItem?
    private var shortcutDiagnostic = DiagnosticItem(
        name: ProductText.text(.settingShortcut),
        status: .warning,
        detail: ProductText.text(.diagnosticShortcutNotRegistered)
    )

    private let statsProvider = SystemStatsProvider()
    private let mediaProvider = NowPlayingMediaProvider()
    private let calendarProvider = CalendarPreviewProvider()
    private let weatherProvider = WeatherProvider()
    private let bluetoothProvider = BluetoothStatusProvider()
    private let syntheticAudioLevelProvider = AudioLevelProvider()
    private let timerNotifier = TimerNotifier()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let settingsStore = UserDefaultsSettingsStore()
        let clipboardStore = JSONClipboardStore()
        let fileShelfStore = JSONFileShelfStore()
        let colorHistoryStore = JSONColorHistoryStore()
        let model = AppModel(
            settingsStore: settingsStore,
            clipboardStore: clipboardStore,
            fileShelfStore: fileShelfStore,
            colorHistoryStore: colorHistoryStore
        )
        self.model = model
        installMainMenu()
        applyActivationPolicy(showDockIcon: model.settings.showDockIcon)
        model.moduleRefreshRequested = { [weak self] feature in
            self?.refresh(feature, forced: true)
        }
        model.mediaActionRequested = { [weak self] action in
            self?.performMediaAction(action)
        }
        model.lyricsRequested = { [weak self, weak model] query, bundleIdentifier in
            self?.lyricsService.request(query, bundleIdentifier: bundleIdentifier) { query, lyrics in
                model?.media.applyLyrics(lyrics, forKey: query.cacheKey)
            }
        }
        model.lyricsCancelled = { [weak self] in
            self?.lyricsService.cancel()
        }
        model.systemVolumeSetRequested = { [weak self] level in
            self?.volumeChangeObserver?.setVolume(level)
        }
        model.settingsRequested = { [weak self] in
            self?.openSettings()
        }
        model.calendarMonthRequested = { [weak self] month in
            self?.calendarProvider.events(inMonth: month) { start, events in
                self?.model?.today.updateMonthEvents(month: start, events: events)
            }
        }
        model.clipboardSidebarToggleRequested = { [weak self] in
            self?.clipboardSidebarController?.toggle()
        }
        volumeChangeObserver = VolumeChangeObserver(
            updateVolume: { [weak model] snapshot in
                model?.media.updateSystemVolume(snapshot)
            },
            post: { [weak model] event in
                model?.postTransientEvent(event)
            }
        )
        brightnessChangeObserver = BrightnessChangeObserver { [weak model] event in
            model?.postTransientEvent(event)
        }
        powerSourceObserver = PowerSourceObserver { [weak model] event in
            model?.postTransientEvent(event)
        }
        bluetoothDeviceObserver = BluetoothDeviceObserver { [weak self, weak model] event in
            model?.postTransientEvent(event)
            self?.refreshBluetooth()
        }
        mediaProvider.startSystemPlaybackMonitoring { [weak self] in
            Task { @MainActor in
                self?.handleMediaPlaybackChanged()
            }
        }

        let notchWindowHost = NotchWindowHost(model: model)
        self.notchWindowHost = notchWindowHost
        let windowSettingsDidChange = model.settingsDidChange
        var shownLanguage = model.settings.languagePreference
        model.settingsDidChange = { [weak self] settings in
            windowSettingsDidChange?(settings)
            if settings.languagePreference != shownLanguage {
                shownLanguage = settings.languagePreference
                self?.menuBarController?.refreshLanguage()
                self?.installMainMenu()
                self?.settingsWindowController?.refreshLanguage()
            }
            self?.syncSystemHUDObservers(settings: settings)
            self?.applyActivationPolicy(showDockIcon: settings.showDockIcon)
            self?.menuBarController?.applySettings(settings)
            self?.menuBarIconHider?.apply(settings)
            self?.registerHotKeys(settings: settings)
            self?.clipboardSidebarController?.applySettings(settings)
            self?.menuBarLyricsController?.update()
        }
        notchWindowHost.show()
        model.syncLaunchAtLogin(registered: LaunchAtLoginController.isEnabled)
        refreshBluetooth()

        settingsWindowController = SettingsWindowController(model: model)
        clipboardSidebarController = ClipboardSidebarController(model: model)
        menuBarLyricsController = MenuBarLyricsController(model: model) { [weak notchWindowHost] in
            notchWindowHost?.placedScreen
        }
        notchWindowHost.placedScreenDidChange = { [weak self] in
            self?.menuBarLyricsController?.update()
        }
        menuBarLyricsController?.update()
        onboardingWindowController = OnboardingWindowController(model: model)
        menuBarController = MenuBarController(
            model: model,
            openSettings: { [weak self] in self?.openSettings() },
            openOnboarding: { [weak self] in self?.showOnboarding() }
        )

        displayObserver = DisplayChangeObserver { [weak self] in
            self?.model?.handle(.displayChanged)
            self?.notchWindowHost?.reposition()
            self?.clipboardSidebarController?.reposition()
            self?.menuBarLyricsController?.update()
        }
        workspaceEventObserver = WorkspaceEventObserver { [weak self] event in
            self?.handleWorkspaceEvent(event)
        }

        hotKeyController = HotKeyController { [weak self] in
            DispatchQueue.main.async {
                self?.model?.handle(.shortcutToggle)
            }
        }
        clipboardHotKeyController = HotKeyController(identifier: 2) { [weak self] in
            DispatchQueue.main.async {
                self?.clipboardSidebarController?.toggle()
            }
        }
        quickPaster = ClipboardQuickPaster(
            clipboard: model.clipboard,
            reportStep: { [weak model] in model?.postTransientEvent(.clipboardGroupStep($0)) },
            willPaste: { [weak self] in
                // Record what the user just copied before borrowing the pasteboard.
                self?.clipboardMonitor?.poll()
            }
        )
        groupHotKeyController = HotKeyController(identifier: 3) { [weak self] in
            DispatchQueue.main.async {
                self?.quickPaste { $0.pasteGroup() }
            }
        }
        let menuBarIconHider = MenuBarIconHider()
        self.menuBarIconHider = menuBarIconHider
        model.menuBarHidingAvailable = menuBarIconHider.isAvailable
        menuBarIconHider.apply(model.settings)
        menuBarHotKeyController = HotKeyController(identifier: 4) { [weak self] in
            DispatchQueue.main.async {
                self?.menuBarIconHider?.toggleReveal()
            }
        }
        model.clipboard.hasGroupsDidChange = { [weak self] _ in
            guard let self, let model = self.model else { return }
            self.registerGroupHotKey(settings: model.settings)
        }
        registerHotKeys(settings: model.settings)
        registerQuickPasteHotKeys(slots: model.clipboard.pinSlots)
        model.clipboard.pinSlotsDidChange = { [weak self] slots in
            self?.registerQuickPasteHotKeys(slots: slots)
        }
        model.shortcutRecordingDidChange = { [weak self] isRecording in
            guard let self else { return }
            if isRecording {
                self.hotKeyController?.unregister()
                self.clipboardHotKeyController?.unregister()
                self.groupHotKeyController?.unregister()
                self.menuBarHotKeyController?.unregister()
                self.registeredShortcuts = nil
                self.registerQuickPasteHotKeys(slots: [])
            } else if let model = self.model {
                self.registerHotKeys(settings: model.settings)
                self.registerQuickPasteHotKeys(slots: model.clipboard.pinSlots)
            }
        }

        clipboardMonitor = ClipboardMonitor(clipboard: model.clipboard)
        clipboardMonitor?.start()
        syncSystemHUDObservers(settings: model.settings)

        startRefreshTimer()
        refresh(.stats, forced: true)
        refresh(.media, forced: true)
        refreshDiagnostics()
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.model?.checkForUpdates()
        }
        if !model.settings.hasCompletedOnboarding {
            showOnboarding()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        refreshTimer?.invalidate()
        mediaNotificationRefreshWorkItem?.cancel()
        mediaProvider.stopSystemPlaybackMonitoring()
        clipboardMonitor?.stop()
        stopSystemHUDObservers()
        hotKeyController?.unregister()
        clipboardHotKeyController?.unregister()
        groupHotKeyController?.unregister()
        menuBarHotKeyController?.unregister()
        menuBarIconHider?.stop()
        registerQuickPasteHotKeys(slots: [])
        workspaceEventObserver?.stop()
    }

    /// Holds a global shortcut only for numbers in use, leaving the rest to
    /// other apps.
    private func registerQuickPasteHotKeys(slots: Set<Int>) {
        for slot in quickPasteHotKeys.keys where !slots.contains(slot) {
            quickPasteHotKeys.removeValue(forKey: slot)?.unregister()
        }
        for slot in slots where quickPasteHotKeys[slot] == nil {
            let controller = HotKeyController(identifier: UInt32(100 + slot)) { [weak self] in
                DispatchQueue.main.async {
                    self?.quickPaste { $0.paste(slot: slot) }
                }
            }
            if case .failed(let message) = controller.register(shortcut: .pinnedPaste(slot: slot)) {
                AppLog.layout.info("quick paste shortcut unavailable: \(message, privacy: .public)")
                continue
            }
            quickPasteHotKeys[slot] = controller
        }
    }

    private func quickPaste(_ paste: @escaping (ClipboardQuickPaster) -> Void) {
        guard let quickPaster else { return }
        guard clipboardSidebarController?.releaseKeyboard() == true else {
            paste(quickPaster)
            return
        }
        // Give the app in front a moment to take the keyboard back.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            paste(quickPaster)
        }
    }

    /// Like the numbers, only held while there is a group to paste from.
    private func registerGroupHotKey(settings: AppSettings) {
        guard model?.clipboard.hasGroups == true, let shortcut = settings.clipboardGroupShortcut else {
            groupHotKeyController?.unregister()
            return
        }
        if case .failed(let message) = groupHotKeyController?.register(shortcut: shortcut) {
            AppLog.layout.info("group paste shortcut unavailable: \(message, privacy: .public)")
        }
    }

    /// Registers the shortcuts set in Settings, skipping the work when none changed.
    private func registerHotKeys(settings: AppSettings) {
        if let registeredShortcuts,
           registeredShortcuts.main == settings.shortcut,
           registeredShortcuts.sidebar == settings.clipboardSidebarShortcut,
           registeredShortcuts.group == settings.clipboardGroupShortcut,
           registeredShortcuts.menuBar == settings.menuBarRevealShortcut {
            return
        }
        registeredShortcuts = (
            settings.shortcut, settings.clipboardSidebarShortcut, settings.clipboardGroupShortcut, settings.menuBarRevealShortcut
        )
        if let menuBarShortcut = settings.menuBarRevealShortcut {
            if case .failed(let message) = menuBarHotKeyController?.register(shortcut: menuBarShortcut) {
                AppLog.layout.info("menu bar shortcut unavailable: \(message, privacy: .public)")
            }
        } else {
            menuBarHotKeyController?.unregister()
        }
        registerGroupHotKey(settings: settings)

        switch hotKeyController?.register(shortcut: settings.shortcut) {
        case .registered:
            shortcutDiagnostic = DiagnosticItem(name: ProductText.text(.settingShortcut), status: .ok, detail: settings.shortcut.displayName)
        case .failed(let message):
            shortcutDiagnostic = DiagnosticItem(name: ProductText.text(.settingShortcut), status: .warning, detail: message)
        case nil:
            shortcutDiagnostic = DiagnosticItem(
                name: ProductText.text(.settingShortcut),
                status: .warning,
                detail: ProductText.text(.diagnosticShortcutControllerUnavailable)
            )
        }

        if let sidebarShortcut = settings.clipboardSidebarShortcut {
            if case .failed(let message) = clipboardHotKeyController?.register(shortcut: sidebarShortcut) {
                AppLog.layout.info("clipboard shortcut unavailable: \(message, privacy: .public)")
            }
        } else {
            clipboardHotKeyController?.unregister()
        }
    }

    /// Clicking the Dock icon, or opening the app again, shows Settings: the
    /// notch itself has no window to bring forward.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return false
    }

    private func openSettings() {
        settingsWindowController?.show()
    }

    @objc private func openSettingsFromMenu(_ sender: Any?) {
        openSettings()
    }

    private func installMainMenu() {
        NSApp.mainMenu = MainMenuFactory.make(settingsTarget: self, settingsAction: #selector(openSettingsFromMenu(_:)))
    }

    private func applyActivationPolicy(showDockIcon: Bool) {
        let policy: NSApplication.ActivationPolicy = showDockIcon ? .regular : .accessory
        guard NSApp.activationPolicy() != policy else { return }
        NSApp.setActivationPolicy(policy)
    }

    private func showOnboarding() {
        onboardingWindowController?.show()
    }

    private func startRefreshTimer() {
        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshVisibleData()
            }
        }
        if let refreshTimer {
            RunLoop.main.add(refreshTimer, forMode: .common)
        }
    }

    private func handleWorkspaceEvent(_ event: NotchEventBridge) {
        switch event {
        case .screenLocked:
            model?.handle(.screenLocked)
        case .screenUnlocked, .displayChanged:
            model?.handle(.displayChanged)
            notchWindowHost?.reposition()
            handleMediaPlaybackChanged()
        case .activeSpaceChanged, .activeApplicationChanged:
            if isFrontmostApplicationFullScreen() {
                model?.handle(.fullscreenDetected)
            } else if model?.surfaceState == .hidden {
                model?.handle(.displayChanged)
            }
            notchWindowHost?.reposition()
        case .applicationLaunched(let bundleIdentifier):
            handleApplicationLifecycleMediaRefresh(bundleIdentifier: bundleIdentifier, launchDelay: 1.2)
        case .applicationTerminated(let bundleIdentifier):
            handleApplicationLifecycleMediaRefresh(bundleIdentifier: bundleIdentifier, launchDelay: 0.12)
        }
    }

    private func handleApplicationLifecycleMediaRefresh(
        bundleIdentifier: String?,
        launchDelay: TimeInterval
    ) {
        guard MediaApplicationEventPolicy.shouldRefreshMedia(for: bundleIdentifier) else { return }
        handleMediaPlaybackChanged(after: launchDelay)
    }

    private func isFrontmostApplicationFullScreen() -> Bool {
        guard let app = NSWorkspace.shared.frontmostApplication else { return false }
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        return windows?.contains { window in
            guard
                let ownerPID = window[kCGWindowOwnerPID as String] as? pid_t,
                ownerPID == app.processIdentifier,
                let bounds = window[kCGWindowBounds as String] as? [String: CGFloat]
            else {
                return false
            }

            let width = bounds["Width"] ?? 0
            let height = bounds["Height"] ?? 0
            return NSScreen.screens.contains { screen in
                abs(width - screen.frame.width) < 4 && abs(height - screen.frame.height) < 4
            }
        } ?? false
    }

    private func refreshVisibleData() {
        guard let model else { return }

        mediaRefreshTick += 1

        if StatsRefreshPolicy.shouldRefresh(
            tick: mediaRefreshTick,
            statsEnabled: model.settings.isEnabled(.stats),
            isExpanded: model.isExpanded,
            selectedModule: model.selectedModule
        ) {
            refresh(.stats)
        }

        // Cheap when nothing moved; a backstop for changes no callback
        // reports (menu bar shown or hidden).
        menuBarLyricsController?.update()

        if model.settings.isEnabled(.media) {
            model.media.advanceProgress(by: 1.0)
        }

        if MediaRefreshPolicy.shouldRefresh(
            tick: mediaRefreshTick,
            mediaEnabled: model.settings.isEnabled(.media),
            isVisible: model.isVisible,
            isExpanded: model.isExpanded,
            selectedModule: model.selectedModule,
            playbackState: model.media.track.playbackState
        ) {
            refresh(.media, forced: true)
        }

        if
            model.settings.isEnabled(.today),
            model.isExpanded,
            model.selectedModule == .today,
            mediaRefreshTick == 1 || mediaRefreshTick % 60 == 0
        {
            refreshCalendar(model: model, requestAccessIfNeeded: true)
        }

        if
            model.settings.isEnabled(.today),
            model.isExpanded,
            model.selectedModule == .today,
            TodayWeatherRefreshPolicy.shouldRefreshWeather(
                tick: mediaRefreshTick,
                hasSnapshot: model.today.weather != nil,
                authorization: weatherAuthorizationForRefresh()
            )
        {
            refreshWeather(model: model, force: true)
        }

        if model.settings.isEnabled(.media) {
            model.media.updateAudioLevel(syntheticAudioLevelProvider.snapshot(mediaTrack: model.media.track))
        }

        if model.settings.isEnabled(.timer), model.tickTimer() == .completed {
            timerNotifier.notifyTimerCompleted()
        }

        if mediaRefreshTick % 10 == 0 {
            refreshDiagnostics()
        }

        if mediaRefreshTick % 86_400 == 0 {
            model.checkForUpdates()
        }
    }

    private func weatherAuthorizationForRefresh() -> WeatherLocationAuthorization {
        switch PermissionCenter.locationStatus {
        case .granted:
            return .authorizedWhenInUse
        case .notGranted:
            return .denied
        }
    }

    private func refresh(_ feature: FeatureID, forced: Bool = false) {
        guard let model else { return }
        guard forced || model.settings.isEnabled(feature) else { return }

        switch feature {
        case .media:
            refreshMedia(model: model)
        case .stats:
            model.stats.update(statsProvider.snapshot())
            refreshDiagnostics()
        case .today:
            refreshCalendar(model: model, requestAccessIfNeeded: forced)
            refreshWeather(model: model, force: forced)
        case .timer, .clipboard, .fileShelf, .colorPicker:
            refreshDiagnostics()
        }
    }

    private func refreshCalendar(model: AppModel, requestAccessIfNeeded: Bool) {
        calendarProvider.refresh(requestAccessIfNeeded: requestAccessIfNeeded) { [weak self] preview, calendarDiagnostic in
            guard let self, let model = self.model else { return }
            model.today.updateCalendar(preview)
            self.refreshDiagnostics(extraItems: [calendarDiagnostic])
        }
    }

    private func refreshWeather(model: AppModel, force: Bool) {
        weatherProvider.refresh(force: force) { [weak self] snapshot, diagnostic in
            guard let self, let model = self.model else { return }
            model.today.updateWeather(snapshot, diagnostic: diagnostic)
            self.refreshDiagnostics(extraItems: [diagnostic])
        }
    }

    private func refreshMedia(model: AppModel) {
        guard !isRefreshingMedia else {
            isMediaRefreshPending = true
            return
        }
        isRefreshingMedia = true
        isMediaRefreshPending = false

        let provider = mediaProvider
        let preference = model.settings.mediaProviderPreference
        let pinned = model.media.pinnedSource
        provider.setMediaPageVisible(model.isExpanded && model.selectedModule == .media)
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let state = provider.currentState(preference: preference, pinnedSource: pinned)
            Task { @MainActor in
                guard let self else { return }
                let shouldRefreshAgain = self.isMediaRefreshPending
                self.isRefreshingMedia = false
                self.isMediaRefreshPending = false
                guard let model = self.model else { return }
                // A different app was picked while this read ran; its own
                // refresh follows.
                guard model.media.pinnedSource == pinned else {
                    if model.settings.isEnabled(.media) { self.refreshMedia(model: model) }
                    return
                }
                model.updateMedia(state.track, sources: state.sources)
                model.media.updateAudioLevel(self.syntheticAudioLevelProvider.snapshot(mediaTrack: model.media.track))
                self.refreshDiagnostics()
                if shouldRefreshAgain, model.settings.isEnabled(.media) {
                    self.refreshMedia(model: model)
                }
            }
        }
    }

    private func handleMediaPlaybackChanged(after delay: TimeInterval = 0.03) {
        guard let model, model.settings.isEnabled(.media) else { return }

        mediaNotificationRefreshWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.mediaNotificationRefreshWorkItem = nil
                self.refresh(.media, forced: true)
            }
        }
        mediaNotificationRefreshWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
    }

    private func performMediaAction(_ action: MediaAction) {
        guard let model else { return }

        let provider = mediaProvider
        let preference = model.settings.mediaProviderPreference
        let pinned = model.media.pinnedSource
        let shown = model.media.currentSourceKey
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            provider.perform(action, preference: preference, source: pinned ?? shown)
            let state = provider.currentState(preference: preference, pinnedSource: pinned)
            Task { @MainActor in
                guard let self, let model = self.model else { return }
                guard model.media.pinnedSource == pinned else { return }
                model.updateMedia(state.track, sources: state.sources)
                model.media.updateAudioLevel(self.syntheticAudioLevelProvider.snapshot(mediaTrack: model.media.track))
                self.refreshDiagnostics()
            }
        }
    }

    private func refreshBluetooth() {
        guard !isRefreshingBluetooth else { return }
        isRefreshingBluetooth = true

        let provider = bluetoothProvider
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let status = provider.currentStatus()
            Task { @MainActor in
                guard let self, let model = self.model else { return }
                self.isRefreshingBluetooth = false
                model.diagnostics.updateBluetooth(status)
                self.refreshDiagnostics()
            }
        }
    }

    private func refreshDiagnostics(extraItems: [DiagnosticItem] = []) {
        guard let model else { return }

        var items: [DiagnosticItem] = [
            DiagnosticItem(
                name: ProductText.text(.diagnosticWindow),
                status: model.isVisible ? .ok : .warning,
                detail: model.isVisible ? ProductText.text(.diagnosticNotchPanelActive) : ProductText.text(.diagnosticNotchPanelHidden)
            ),
            DiagnosticItem(
                name: ProductText.text(.featureMedia),
                status: model.media.track.playbackState == .unavailable ? .warning : .ok,
                detail: model.media.track.sourceName
            ),
            DiagnosticItem(
                name: ProductText.text(.featureStats),
                status: .ok,
                detail: ProductText.text(
                    .diagnosticCPUAndMemory,
                    Int(model.stats.snapshot.cpuUsage * 100),
                    Int(model.stats.snapshot.memoryUsage * 100)
                )
            ),
            DiagnosticItem(
                name: ProductText.text(.featureClipboard),
                status: .ok,
                detail: model.settings.clipboardMonitoringEnabled
                    ? ProductText.text(.diagnosticTextEntries, model.clipboard.history.entries.count)
                    : ProductText.text(.diagnosticClipboardPaused)
            ),
            DiagnosticItem(
                name: ProductText.text(.featureFiles),
                status: .ok,
                detail: ProductText.text(.diagnosticFiles, model.fileShelf.shelf.items.count)
            ),
            DiagnosticItem(
                name: ProductText.text(.settingBluetooth),
                status: model.diagnostics.bluetooth.isAvailable ? .ok : .warning,
                detail: model.diagnostics.bluetooth.summary
            ),
            DiagnosticItem(
                name: ProductText.text(.sectionUpdates),
                status: updateDiagnosticStatus(model.updates.status),
                detail: model.updates.status.detail
            ),
            shortcutDiagnostic
        ]
        items.append(contentsOf: statsProvider.diagnosticItems)
        items.append(syntheticAudioLevelProvider.diagnosticItem)
        items.append(contentsOf: systemHUDDiagnostics())

        if model.settings.isEnabled(.today), extraItems.isEmpty {
            let calendarGranted = PermissionCenter.calendarStatus == .granted
            items.append(
                DiagnosticItem(
                    name: ProductText.text(.permissionCalendar),
                    status: calendarGranted ? .ok : .warning,
                    detail: calendarGranted
                        ? ProductText.text(.diagnosticUpcomingEvents, model.today.calendar.events.count)
                        : ProductText.text(.diagnosticCalendarPermissionDenied)
                )
            )
        }

        if model.settings.isEnabled(.today), extraItems.isEmpty {
            items.append(
                model.today.weatherDiagnostic ?? DiagnosticItem(
                    name: ProductText.text(.weatherGeneric),
                    status: .ok,
                    detail: ProductText.text(.diagnosticWeatherNotRefreshed)
                )
            )
        }

        items.append(contentsOf: extraItems)
        model.diagnostics.update(DiagnosticsReport(items: items))
    }

    private func updateDiagnosticStatus(_ status: UpdateStatus) -> DiagnosticStatus {
        switch status {
        case .notConfigured, .checking, .current, .unpublished, .available:
            return .ok
        case .failed:
            return .warning
        }
    }

    private func syncSystemHUDObservers(settings: AppSettings) {
        volumeChangeObserver?.start()

        if settings.hudBrightnessEnabled {
            brightnessChangeObserver?.start()
        } else {
            brightnessChangeObserver?.stop()
        }

        if settings.hudPowerEnabled {
            powerSourceObserver?.start()
        } else {
            powerSourceObserver?.stop()
        }

        if settings.hudBluetoothEnabled {
            bluetoothDeviceObserver?.start()
        } else {
            bluetoothDeviceObserver?.stop()
        }

        refreshDiagnostics()
    }

    private func stopSystemHUDObservers() {
        volumeChangeObserver?.stop()
        brightnessChangeObserver?.stop()
        powerSourceObserver?.stop()
        bluetoothDeviceObserver?.stop()
    }

    private func systemHUDDiagnostics() -> [DiagnosticItem] {
        [
            volumeChangeObserver?.diagnosticItem,
            brightnessChangeObserver?.diagnosticItem,
            powerSourceObserver?.diagnosticItem,
            bluetoothDeviceObserver?.diagnosticItem
        ].compactMap { $0 }
    }
}
