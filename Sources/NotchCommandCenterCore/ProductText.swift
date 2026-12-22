import Foundation

public enum ProductLanguage: Equatable, Sendable {
    case english
    case simplifiedChinese

    /// The language the app shows: the one picked in Settings, or the
    /// system's when following it.
    public static var current: ProductLanguage {
        resolve(override: LanguageOverride.shared.value, systemLanguages: Locale.preferredLanguages)
    }

    public static func resolve(override: ProductLanguage?, systemLanguages: [String]) -> ProductLanguage {
        override ?? preferred(from: systemLanguages)
    }

    /// Applies the language picked in Settings; `nil` follows the system.
    public static func setOverride(_ language: ProductLanguage?) {
        LanguageOverride.shared.value = language
    }

    public static func preferred(from identifiers: [String]) -> ProductLanguage {
        guard let first = identifiers.first?.lowercased() else { return .english }
        return first.hasPrefix("zh") ? .simplifiedChinese : .english
    }
}

/// Read from any thread by formatters, so guarded by a lock.
private final class LanguageOverride: @unchecked Sendable {
    static let shared = LanguageOverride()
    private let lock = NSLock()
    private var stored: ProductLanguage?

    var value: ProductLanguage? {
        get { lock.withLock { stored } }
        set { lock.withLock { stored = newValue } }
    }
}

/// The language chosen in Settings.
public enum LanguagePreference: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case simplifiedChinese
    case english

    public var id: String { rawValue }

    /// `nil` means follow the system.
    public var language: ProductLanguage? {
        switch self {
        case .system: nil
        case .simplifiedChinese: .simplifiedChinese
        case .english: .english
        }
    }

    /// Each language is named in itself so it can be found from either.
    public var displayName: String {
        switch self {
        case .system: ProductText.text(.languageSystem)
        case .simplifiedChinese: "简体中文"
        case .english: "English"
        }
    }
}

public enum ProductTextKey: String, CaseIterable, Sendable {
    case appName
    case featureMedia
    case featureStats
    case featureToday
    case featureTimer
    case featureClipboard
    case featureFiles
    case featureColor
    case statsCPU
    case statsMemory
    case statsGPU
    case statsTemperature
    case statsNetwork
    case statsDisk
    case statsBattery
    case statsDown
    case statsUp
    case statsRead
    case statsWrite
    case statsCPUTooltip
    case statsMemoryTooltip
    case statsGPUTooltip
    case statsTemperatureTooltip
    case statsNetworkTooltip
    case statsNetworkDownTooltip
    case statsNetworkUpTooltip
    case statsDiskTooltip
    case statsDiskReadTooltip
    case statsDiskWriteTooltip
    case statsBatteryTooltip
    case displayNotchedPreferred
    case displayMain
    case displayMouse
    case mediaProviderAutomatic
    case mediaProviderAppleMusic
    case mediaProviderSpotify
    case permissionGranted
    case permissionNotGranted
    case permissionRequestedOnMediaUse
    case diagnosticOK
    case diagnosticWarning
    case diagnosticFailed
    case weatherClear
    case weatherPartlyCloudy
    case weatherFog
    case weatherDrizzle
    case weatherRain
    case weatherSnow
    case weatherThunderstorm
    case weatherGeneric
    case menuOpenNotch
    case menuCloseNotch
    case menuPinNotch
    case menuUnpinNotch
    case menuSettings
    case menuClipboardHistory
    case settingShowLyrics
    case settingShowLyricsDetail
    case settingLyricsOffset
    case settingLyricsOffsetDetail
    case settingMenuBarLyrics
    case menuShowOnboarding
    case menuDownloadUpdate
    case menuQuit
    case mainMenuHide
    case mainMenuHideOthers
    case mainMenuShowAll
    case mainMenuEdit
    case mainMenuUndo
    case mainMenuRedo
    case mainMenuCut
    case mainMenuCopy
    case mainMenuPaste
    case mainMenuSelectAll
    case mainMenuWindow
    case mainMenuMinimize
    case mainMenuCloseWindow
    case tabGeneral
    case tabDiagnostics
    case tabMenuBar
    case settingMenuBarHiding
    case settingMenuBarHidingDetail
    case settingMenuBarHidingUnavailable
    case settingMenuBarHidingLimits
    case settingMenuBarRevealShortcut
    case sectionMenuBarAlwaysShown
    case settingMenuBarAlwaysShownDetail
    case sectionMenuBarSystemIcons
    case menuBarSystemIconInputMenu
    case menuBarSystemIconSearch
    case sectionMenuBarApps
    case sectionMenuBarOtherApps
    case menuBarAppNotRunning
    case sectionModules
    case sectionApplication
    case quitApp
    case settingShowDockIcon
    case settingShowMenuBarIcon
    case settingMenuBarIconHiddenDetail
    case settingMenuBarIconBlockedDetail
    case openMenuBarSettings
    case sectionLyrics
    case sectionNotch
    case settingDisplay
    case settingWingWidth
    case settingExpandedWidth
    case settingExpandedHeight
    case settingTopOffset
    case sectionBehavior
    case settingHoverOpen
    case settingHoverClose
    case settingLaunchAtLogin
    case settingSwipeOpenClose
    case settingSwipeMediaControls
    case settingShortcut
    case sectionClipboard
    case settingRecordTextHistory
    case settingProtectSensitiveText
    case clearHistory
    case sectionLiveActivities
    case settingMediaChanges
    case settingVolume
    case soundOutput
    case volumeUnavailable
    case settingBrightness
    case settingPower
    case settingBluetooth
    case sectionPermissions
    case permissionCalendar
    case permissionAutomation
    case permissionLocation
    case permissionAccessibility
    case diagnosticsOverall
    case exportDiagnostics
    case diagnosticWindow
    case noDiagnosticsYet
    case sectionUpdates
    case checkNow
    case status
    case downloadUpdate
    case download
    case onboardingIntro
    case onboardingPermissionsTitle
    case onboardingPermissionsBody
    case onboardingCalendarDescription
    case onboardingAutomationDescription
    case onboardingLocationDescription
    case onboardingPermissionsSkipNote
    case skip
    case back
    case next
    case finish
    case grant
    case grantAccess
    case emptyNoModulesTitle
    case emptyNoModulesMessage
    case emptyNothingPlayingTitle
    case emptyNothingPlayingMessage
    case emptyClipboardTitle
    case emptyClipboardMessage
    case clipboardImage
    case clipboardPinned
    case clipboardRecent
    case clipboardCopied
    case recordingOff
    case turnOn
    case pin
    case unpin
    case copy
    case delete
    case emptyShelfTitle
    case emptyShelfMessage
    case add
    case addFiles
    case remove
    case reveal
    case emptyColorsTitle
    case pickColor
    case weatherUnavailableLocationOff
    case weatherRefreshing
    case weatherTemporarilyUnavailable
    case weatherRetryingLater
    case weatherRequestTimedOut
    case calendarAccessOff
    case noMoreEventsToday
    case calendarFallback
    case stop
    case start
    case previous
    case playPause
    case nowPlayingNext
    case charging
    case onBattery
    case connected
    case disconnected
    case bluetoothDevice
    case updateNoFeed
    case updateChecking
    case updateCurrent
    case updateAvailable
    case updateFailed
    case updateNoFeedDetail
    case updateCheckingDetail
    case updateCurrentDetail
    case downloadIdle
    case downloadSaved
    case updateDownloaded
    case updateOpenedInstruction
    case updateSavedInstruction
    case okButton
    case timerCompleteTitle
    case timerCompleteBody
    case untitledEvent
    case allDay
    case diagnosticNotchPanelActive
    case diagnosticNotchPanelHidden
    case diagnosticCPUAndMemory
    case diagnosticTextEntries
    case diagnosticClipboardPaused
    case diagnosticFiles
    case diagnosticCalendarPermissionDenied
    case diagnosticUpcomingEvents
    case diagnosticWeatherNotRefreshed
    case diagnosticShortcutNotRegistered
    case diagnosticShortcutControllerUnavailable
    case diagnosticAudioVisualizer
    case diagnosticAudioSynthetic
    case bluetoothUnknown
    case diagnosticVolumeHUD
    case diagnosticBrightnessHUD
    case diagnosticPowerHUD
    case diagnosticBluetoothHUD
    case diagnosticDiskStats
    case diagnosticGPUStats
    case diagnosticCPUTemperature
    case diagnosticTurnedOff
    case diagnosticStarting
    case diagnosticWorking
    case diagnosticNoOutputDevice
    case diagnosticVolumeReadOnly
    case diagnosticBrightnessUnavailable
    case diagnosticPowerUnavailable
    case diagnosticNotMeasured
    case diagnosticDiskUnavailable
    case diagnosticGPUUnavailable
    case diagnosticTemperatureUnavailable
    case diagnosticTemperatureValue
    case diagnosticClipboardSkippedSensitive
    case updateUnpublished
    case updateUnpublishedDetail
    case updateFeedHTTPError
    case updateFeedUnreadable
    case bluetoothUnavailable
    case bluetoothConnectedDeviceSingular
    case bluetoothConnectedDevicePlural
    case timerMinutes
    case timerEndsAt
    case eventInMinutes
    case shelfItemCount
    case shelfRemoveAll
    case shelfDropHere
    case colorRecent
    case colorCopyHex
    case dragToMove
    case openSourceApp
    case justNow
    case timerEndsLabel
    case timerDragHint
    case shelfAirDropAll
    case shelfAirDropHint
    case clipboardAllHistory
    case clipboardFilterAll
    case clipboardFilterText
    case clipboardFilterLink
    case clipboardFilterCode
    case clipboardFilterColor
    case clipboardFilterFile
    case clipboardFilesMissing
    case clipboardNewerPage
    case clipboardOlderPage
    case clipboardCombine
    case clipboardCopyGroup
    case clipboardCopyAsRowDetail
    case clipboardCopyAsColumnDetail
    case clipboardUnnamedGroup
    case clipboardUseGroup
    case clipboardUseGroupDetail
    case clipboardCurrentGroup
    case clipboardGroupPasteHint
    case clipboardGroupCopyHint
    case settingClipboardGroupShortcut
    case clipboardRenameGroup
    case clipboardGroupNamePlaceholder
    case clipboardAddToGroup
    case clipboardCopyAsRow
    case clipboardCopyAsColumn
    case clipboardUngroup
    case clipboardRemoveFromGroup
    case clipboardMoveUp
    case clipboardMoveDown
    case clipboardFilterGroup
    case clipboardFoldGroups
    case clipboardUnfoldGroups
    case clipboardGroupCopiedStep
    case clipboardCharacterCount
    case clipboardKeepOpen
    case clipboardStopKeepingOpen
    case clipboardAllowDirectPaste
    case clipboardAllowDirectPasteDetail
    case quickPasteNeedsAccessTitle
    case quickPasteNeedsAccessMessage
    case quickPasteCopyOnly
    case quickPasteAllowThisApp
    case clipboardSearch
    case clipboardNoMatches
    case clipboardToday
    case clipboardEarlier
    case clipboardClearUnpinned
    case clipboardItemCount
    case recordingOn
    case close
    case timerRemaining
    case mediaAudioOnlySubtitle
    case mediaAudioOnlyHint
    case mediaNotControllableHint
    case mediaSwitchSource
    case mediaSourceSwitcherHint
    case shortcutRecorderHelp
    case shortcutClear
    case shortcutNeedsModifier
    case shortcutPressKeys
    case shortcutNone
    case settingClipboardSidebarShortcut
    case settingClipboardSidebarAutoHide
    case statsDiskSpace
    case statsDiskSpaceTooltip
    case calendarBackToToday
    case calendarNoEventsOnDay
    case timerPaused
    case settingClipboardSidebarEdge
    case edgeLeft
    case edgeRight
    case clipboardSidebarDragHint
    case settingLanguage
    case languageSystem
    case timerMinuteUnit
    case timerDuration
    case timerPause
    case timerResume
}

public enum ProductText {
    public static func text(_ key: ProductTextKey, language: ProductLanguage = .current) -> String {
        switch language {
        case .english:
            return english[key] ?? key.rawValue
        case .simplifiedChinese:
            return simplifiedChinese[key] ?? english[key] ?? key.rawValue
        }
    }

    public static func text(_ key: ProductTextKey, _ arguments: CVarArg..., language: ProductLanguage = .current) -> String {
        String(format: text(key, language: language), arguments: arguments)
    }

    private static let english: [ProductTextKey: String] = [
        .appName: "Eave",
        .featureMedia: "Media",
        .featureStats: "Stats",
        .featureToday: "Today",
        .featureTimer: "Timer",
        .featureClipboard: "Clipboard",
        .featureFiles: "Files",
        .featureColor: "Color",
        .statsCPU: "CPU",
        .statsMemory: "Memory",
        .statsGPU: "GPU",
        .statsTemperature: "Temp",
        .statsNetwork: "Network",
        .statsDisk: "Disk",
        .statsBattery: "Battery",
        .statsDown: "Down",
        .statsUp: "Up",
        .statsRead: "Read",
        .statsWrite: "Write",
        .statsCPUTooltip: "CPU usage: percentage of processor time currently in use.",
        .statsMemoryTooltip: "Memory usage: the share of physical memory in use.",
        .statsGPUTooltip: "GPU usage: highest sampled GPU utilization.",
        .statsTemperatureTooltip: "CPU temperature, averaged across the core sensors.",
        .statsNetworkTooltip: "Current network speed across all active connections.",
        .statsNetworkDownTooltip: "Download rate: bytes received per second.",
        .statsNetworkUpTooltip: "Upload rate: bytes sent per second.",
        .statsDiskTooltip: "Current disk read and write speed.",
        .statsDiskReadTooltip: "Disk read rate: bytes read per second.",
        .statsDiskWriteTooltip: "Disk write rate: bytes written per second.",
        .statsBatteryTooltip: "Battery percentage and whether the Mac is charging.",
        .displayNotchedPreferred: "Notched display first",
        .displayMain: "Main display",
        .displayMouse: "Display with the pointer",
        .mediaProviderAutomatic: "Automatic",
        .mediaProviderAppleMusic: "Apple Music",
        .mediaProviderSpotify: "Spotify",
        .permissionGranted: "Granted",
        .permissionNotGranted: "Not granted",
        .permissionRequestedOnMediaUse: "Asked when you use media",
        .diagnosticOK: "OK",
        .diagnosticWarning: "Warning",
        .diagnosticFailed: "Failed",
        .weatherClear: "Clear",
        .weatherPartlyCloudy: "Partly cloudy",
        .weatherFog: "Fog",
        .weatherDrizzle: "Drizzle",
        .weatherRain: "Rain",
        .weatherSnow: "Snow",
        .weatherThunderstorm: "Thunderstorm",
        .weatherGeneric: "Weather",
        .menuOpenNotch: "Open Notch Panel",
        .menuCloseNotch: "Close Notch Panel",
        .menuPinNotch: "Pin Notch Panel",
        .menuUnpinNotch: "Unpin Notch Panel",
        .mainMenuHide: "Hide %@",
        .mainMenuHideOthers: "Hide Others",
        .mainMenuShowAll: "Show All",
        .mainMenuEdit: "Edit",
        .mainMenuUndo: "Undo",
        .mainMenuRedo: "Redo",
        .mainMenuCut: "Cut",
        .mainMenuCopy: "Copy",
        .mainMenuPaste: "Paste",
        .mainMenuSelectAll: "Select All",
        .mainMenuWindow: "Window",
        .mainMenuMinimize: "Minimize",
        .mainMenuCloseWindow: "Close Window",
        .menuSettings: "Settings",
        .menuClipboardHistory: "Clipboard History",
        .settingShowLyrics: "Show lyrics",
        .settingLyricsOffset: "Lyrics timing",
        .settingMenuBarLyrics: "Show lyrics in other displays' menu bars",
        .settingLyricsOffsetDetail: "Slide right if lyrics appear late, left if they appear early.",
        .settingShowLyricsDetail: "Looks up the song title, artist and length on NetEase Cloud Music, QQ Music and LRCLIB.",
        .menuShowOnboarding: "Show Welcome Guide",
        .menuDownloadUpdate: "Download Update",
        .menuQuit: "Quit",
        .tabGeneral: "General",
        .tabDiagnostics: "Diagnostics",
        .tabMenuBar: "Menu Bar",
        .settingMenuBarHiding: "Tuck away menu bar icons",
        .settingMenuBarHidingDetail: "Rest the pointer on the right of the menu bar to show them. They tuck away 3 seconds after it leaves.",
        .settingMenuBarHidingUnavailable: "Needs macOS 27 or later.",
        .settingMenuBarHidingLimits: "While icons are tucked away, macOS also hides some of its own, such as Focus and Now Playing. Apps outside the Applications folder can't stay shown. To open Notification Center from the clock, rest on the menu bar first.",
        .settingMenuBarRevealShortcut: "Show or tuck away shortcut",
        .sectionMenuBarAlwaysShown: "Always shown",
        .settingMenuBarAlwaysShownDetail: "Everything is tucked away by default. Turn on the icons you want to keep seeing. The clock, Wi‑Fi, battery and Control Center always stay.",
        .sectionMenuBarSystemIcons: "macOS icons",
        .menuBarSystemIconInputMenu: "Input menu",
        .menuBarSystemIconSearch: "Search",
        .sectionMenuBarApps: "Menu bar apps",
        .sectionMenuBarOtherApps: "Other open apps",
        .menuBarAppNotRunning: "Not running",
        .sectionModules: "Modules",
        .sectionApplication: "Application",
        .quitApp: "Quit Eave",
        .settingShowDockIcon: "Show Dock icon",
        .settingShowMenuBarIcon: "Show menu bar icon",
        .settingMenuBarIconHiddenDetail: "To come back to Settings, open Eave again from Applications or Spotlight.",
        .settingMenuBarIconBlockedDetail: "macOS is keeping this icon off. Turn on Eave in System Settings → Menu Bar.",
        .openMenuBarSettings: "Open Menu Bar Settings",
        .sectionLyrics: "Lyrics",
        .sectionNotch: "Notch",
        .settingDisplay: "Display",
        .settingWingWidth: "Wing width",
        .settingExpandedWidth: "Expanded width",
        .settingExpandedHeight: "Expanded height",
        .settingTopOffset: "Top offset",
        .sectionBehavior: "Behavior",
        .settingHoverOpen: "Open delay",
        .settingHoverClose: "Close delay",
        .settingLaunchAtLogin: "Launch at login",
        .settingSwipeOpenClose: "Swipe to open and close",
        .settingSwipeMediaControls: "Swipe to control media",
        .settingShortcut: "Shortcut",
        .sectionClipboard: "Clipboard",
        .settingRecordTextHistory: "Keep clipboard history",
        .settingProtectSensitiveText: "Skip passwords and keys",
        .clearHistory: "Clear History",
        .sectionLiveActivities: "Notch notices",
        .settingMediaChanges: "Song changes",
        .settingVolume: "Volume",
        .soundOutput: "Sound Output",
        .volumeUnavailable: "Volume unavailable",
        .settingBrightness: "Brightness",
        .settingPower: "Power",
        .settingBluetooth: "Bluetooth",
        .sectionPermissions: "Permissions",
        .permissionCalendar: "Calendar",
        .permissionAutomation: "Automation",
        .permissionLocation: "Location",
        .permissionAccessibility: "Accessibility (paste with shortcuts)",
        .diagnosticsOverall: "Overall",
        .exportDiagnostics: "Export Diagnostics",
        .diagnosticWindow: "Window",
        .noDiagnosticsYet: "No diagnostics yet",
        .sectionUpdates: "Updates",
        .checkNow: "Check Now",
        .status: "Status",
        .downloadUpdate: "Download Update",
        .download: "Download",
        .onboardingIntro: "Quick controls live around the notch. Open them by hovering, with a shortcut, or with a trackpad swipe.",
        .onboardingPermissionsTitle: "Asked only once",
        .onboardingPermissionsBody: "macOS asks once per permission. You won't be asked again.",
        .onboardingCalendarDescription: "Show your next events in the Today panel.",
        .onboardingAutomationDescription: "Control playback in Music, Spotify, and supported browsers.",
        .onboardingLocationDescription: "Show local weather in the Today panel.",
        .onboardingPermissionsSkipNote: "All permissions can be skipped and granted later.",
        .skip: "Skip",
        .back: "Back",
        .next: "Next",
        .finish: "Finish",
        .grant: "Grant",
        .grantAccess: "Grant Access",
        .emptyNoModulesTitle: "No modules enabled",
        .emptyNoModulesMessage: "Turn on a module in Settings.",
        .emptyNothingPlayingTitle: "Nothing playing",
        .emptyNothingPlayingMessage: "Start playback in any app.",
        .emptyClipboardTitle: "Clipboard history is empty",
        .emptyClipboardMessage: "Things you copy will appear here.",
        .clipboardImage: "Image",
        .clipboardPinned: "Pinned",
        .clipboardRecent: "Recent",
        .clipboardCopied: "Copied",
        .recordingOff: "Recording is off",
        .turnOn: "Turn On",
        .pin: "Pin",
        .unpin: "Unpin",
        .copy: "Copy",
        .delete: "Delete",
        .emptyShelfTitle: "No files on the shelf",
        .emptyShelfMessage: "Drag files here, or click Add.",
        .add: "Add",
        .addFiles: "Add files",
        .remove: "Remove",
        .reveal: "Reveal",
        .emptyColorsTitle: "No colors saved",
        .pickColor: "Pick Color",
        .weatherUnavailableLocationOff: "Weather unavailable: location is off",
        .weatherRefreshing: "Fetching weather",
        .weatherTemporarilyUnavailable: "Weather unavailable",
        .weatherRetryingLater: "Will retry automatically",
        .weatherRequestTimedOut: "Weather request timed out",
        .calendarAccessOff: "Calendar access is off",
        .noMoreEventsToday: "No more events today",
        .calendarFallback: "Calendar",
        .stop: "Stop",
        .start: "Start",
        .timerMinutes: "%d min",
        .timerEndsAt: "Ends %@",
        .eventInMinutes: "in %d min",
        .shelfItemCount: "%d on the shelf",
        .shelfRemoveAll: "Remove all",
        .shelfDropHere: "Drop here",
        .colorRecent: "Recent colors",
        .colorCopyHex: "Copy HEX",
        .dragToMove: "Drag to move",
        .openSourceApp: "Open %@",
        .justNow: "Just now",
        .timerEndsLabel: "Ends at",
        .timerDragHint: "Drag, swipe or click the ruler to set the time.",
        .shelfAirDropAll: "AirDrop all",
        .shelfAirDropHint: "Drop files to send",
        .clipboardAllHistory: "All history",
        .clipboardFilterAll: "All",
        .clipboardFilterText: "Text",
        .clipboardFilterLink: "Links",
        .clipboardFilterCode: "Code",
        .clipboardFilterColor: "Colors",
        .clipboardFilterFile: "Files",
        .clipboardFilesMissing: "File not found",
        .clipboardNewerPage: "Newer",
        .clipboardOlderPage: "Older",
        .clipboardCombine: "Make a group",
        .clipboardCopyGroup: "Copy all",
        .clipboardCopyAsRowDetail: "Paste once in a spreadsheet to fill the cells to the right",
        .clipboardCopyAsColumnDetail: "Paste once in a spreadsheet to fill the cells below",
        .clipboardUnnamedGroup: "Unnamed group",
        .clipboardUseGroup: "Use",
        .clipboardUseGroupDetail: "The group shortcut takes entries from this group",
        .clipboardCurrentGroup: "Current",
        .clipboardGroupPasteHint: "%@ pastes one by one",
        .clipboardGroupCopyHint: "%@ copies one by one",
        .settingClipboardGroupShortcut: "Paste from current group",
        .clipboardRenameGroup: "Name",
        .clipboardGroupNamePlaceholder: "Name this group",
        .clipboardAddToGroup: "Add to group",
        .clipboardCopyAsRow: "Across a row",
        .clipboardCopyAsColumn: "Down a column",
        .clipboardUngroup: "Split up",
        .clipboardRemoveFromGroup: "Take out of group",
        .clipboardMoveUp: "Move up",
        .clipboardMoveDown: "Move down",
        .clipboardFilterGroup: "Groups",
        .clipboardFoldGroups: "Hide groups",
        .clipboardUnfoldGroups: "Show groups",
        .clipboardGroupCopiedStep: "Copied %d of %d",
        .clipboardCharacterCount: "%d characters",
        .clipboardKeepOpen: "Keep open while working elsewhere",
        .clipboardStopKeepingOpen: "Stop keeping open",
        .clipboardAllowDirectPaste: "Allow direct paste",
        .clipboardAllowDirectPasteDetail: "Lets ⌥⌘1–9 paste pinned entries into the current app. Until then they are only copied.",
        .quickPasteNeedsAccessTitle: "Copied, but not pasted",
        .quickPasteNeedsAccessMessage: "Press ⌘V to paste it. To paste in one step, Eave needs permission to control %@. Allow this app only; never choose to override all protections.",
        .quickPasteCopyOnly: "Just copy from now on",
        .quickPasteAllowThisApp: "Allow this app",
        .clipboardSearch: "Search clipboard",
        .clipboardNoMatches: "No matches",
        .clipboardToday: "Today",
        .clipboardEarlier: "Earlier",
        .clipboardClearUnpinned: "Clear unpinned",
        .clipboardItemCount: "%d items",
        .recordingOn: "Recording",
        .close: "Close",
        .timerRemaining: "left",
        .mediaAudioOnlySubtitle: "Playing sound",
        .mediaAudioOnlyHint: "This app doesn't share what it's playing, so it can't be controlled from here.",
        .mediaNotControllableHint: "Another app has macOS's playback controls right now. Control this one in its own window.",
        .mediaSwitchSource: "Show %@",
        .mediaSourceSwitcherHint: "Several apps are playing. Click an icon or drag the artwork sideways to switch; the controls follow the app shown.",
        .shortcutRecorderHelp: "Click, then press the new shortcut. Esc cancels.",
        .shortcutClear: "Turn off shortcut",
        .shortcutNeedsModifier: "Add ⌘, ⌥ or ⌃",
        .shortcutPressKeys: "Press keys…",
        .shortcutNone: "None",
        .settingClipboardSidebarShortcut: "History sidebar shortcut",
        .settingClipboardSidebarAutoHide: "Tuck the sidebar into the screen edge; hover to show it",
        .statsDiskSpace: "Free space",
        .statsDiskSpaceTooltip: "Free space on the startup disk; the bar shows how full it is.",
        .calendarBackToToday: "Today",
        .calendarNoEventsOnDay: "Nothing scheduled this day",
        .timerPaused: "Paused",
        .settingClipboardSidebarEdge: "Screen side",
        .edgeLeft: "Left",
        .edgeRight: "Right",
        .clipboardSidebarDragHint: "Drag to dock on the left or right",
        .settingLanguage: "Language",
        .languageSystem: "Follow System",
        .timerMinuteUnit: "min",
        .timerDuration: "Duration",
        .timerPause: "Pause",
        .timerResume: "Resume",
        .previous: "Previous",
        .playPause: "Play / Pause",
        .nowPlayingNext: "Next",
        .charging: "Charging",
        .onBattery: "On Battery",
        .connected: "Connected",
        .disconnected: "Disconnected",
        .bluetoothDevice: "Bluetooth Device",
        .updateNoFeed: "Not checked",
        .updateChecking: "Checking",
        .updateCurrent: "Current",
        .updateAvailable: "Version %@ available",
        .updateFailed: "Failed",
        .updateNoFeedDetail: "Hasn't checked for updates yet",
        .updateCheckingDetail: "Looking for a new version",
        .updateCurrentDetail: "No newer release found",
        .downloadIdle: "Idle",
        .downloadSaved: "Saved %@",
        .updateDownloaded: "Update Downloaded",
        .updateOpenedInstruction: "Opened %@. Drag Eave to Applications to finish installing the update.",
        .updateSavedInstruction: "Saved %@ in Downloads. Open it, then drag Eave to Applications to finish installing the update.",
        .okButton: "OK",
        .timerCompleteTitle: "Timer Finished",
        .timerCompleteBody: "Your timer has finished.",
        .untitledEvent: "Untitled Event",
        .allDay: "All day",
        .diagnosticNotchPanelActive: "Notch panel active",
        .diagnosticNotchPanelHidden: "Notch panel hidden",
        .diagnosticCPUAndMemory: "CPU %d%%, memory %d%%",
        .diagnosticTextEntries: "%d text entries",
        .diagnosticClipboardPaused: "Clipboard history is off",
        .diagnosticFiles: "%d files",
        .diagnosticCalendarPermissionDenied: "Calendar permission is not granted",
        .diagnosticUpcomingEvents: "%d upcoming events",
        .diagnosticWeatherNotRefreshed: "Refreshes when you open Today",
        .diagnosticShortcutNotRegistered: "Shortcut not registered",
        .diagnosticShortcutControllerUnavailable: "Shortcut controller unavailable",
        .diagnosticAudioVisualizer: "Audio bars",
        .diagnosticAudioSynthetic: "Simulated, in time with the music",
        .bluetoothUnknown: "Unknown",
        .diagnosticVolumeHUD: "Volume notifications",
        .diagnosticBrightnessHUD: "Brightness notifications",
        .diagnosticPowerHUD: "Power notifications",
        .diagnosticBluetoothHUD: "Bluetooth notifications",
        .diagnosticDiskStats: "Disk activity",
        .diagnosticGPUStats: "GPU usage",
        .diagnosticCPUTemperature: "CPU temperature",
        .diagnosticTurnedOff: "Turned off",
        .diagnosticStarting: "Starting…",
        .diagnosticWorking: "Working",
        .diagnosticNoOutputDevice: "No sound output device",
        .diagnosticVolumeReadOnly: "This output device doesn't report its volume",
        .diagnosticBrightnessUnavailable: "This display doesn't report its brightness",
        .diagnosticPowerUnavailable: "Can't read the power source",
        .diagnosticNotMeasured: "Not measured yet",
        .diagnosticDiskUnavailable: "Disk activity can't be read on this Mac",
        .diagnosticGPUUnavailable: "GPU usage can't be read on this Mac",
        .diagnosticTemperatureUnavailable: "Temperature can't be read on this Mac",
        .diagnosticTemperatureValue: "%d °C",
        .diagnosticClipboardSkippedSensitive: "Skipped text that looked like a password or key",
        .updateUnpublished: "No release yet",
        .updateUnpublishedDetail: "The update feed has no published release yet.",
        .updateFeedHTTPError: "The update feed returned an error (HTTP %d).",
        .updateFeedUnreadable: "The update feed doesn't contain a valid release.",
        .bluetoothUnavailable: "Unavailable",
        .bluetoothConnectedDeviceSingular: "1 connected device",
        .bluetoothConnectedDevicePlural: "%d connected devices"
    ]

    private static let simplifiedChinese: [ProductTextKey: String] = [
        .appName: "Eave",
        .featureMedia: "媒体",
        .featureStats: "状态",
        .featureToday: "今日",
        .featureTimer: "计时器",
        .featureClipboard: "剪贴板",
        .featureFiles: "文件",
        .featureColor: "颜色",
        .statsCPU: "CPU",
        .statsMemory: "内存",
        .statsGPU: "GPU",
        .statsTemperature: "温度",
        .statsNetwork: "网络",
        .statsDisk: "磁盘",
        .statsBattery: "电池",
        .statsDown: "下行",
        .statsUp: "上行",
        .statsRead: "读取",
        .statsWrite: "写入",
        .statsCPUTooltip: "CPU 使用率：当前正在使用的处理器时间占比。",
        .statsMemoryTooltip: "内存使用率：正在使用的物理内存占比。",
        .statsGPUTooltip: "GPU 使用率：当前采样到的最高 GPU 占用。",
        .statsTemperatureTooltip: "CPU 温度：各核心传感器的平均值。",
        .statsNetworkTooltip: "当前网速：统计所有正在使用的网络连接。",
        .statsNetworkDownTooltip: "下载速率：每秒接收的字节数。",
        .statsNetworkUpTooltip: "上传速率：每秒发送的字节数。",
        .statsDiskTooltip: "当前磁盘读写速度。",
        .statsDiskReadTooltip: "磁盘读取速率：每秒读取的字节数。",
        .statsDiskWriteTooltip: "磁盘写入速率：每秒写入的字节数。",
        .statsBatteryTooltip: "电池电量以及当前是否正在充电。",
        .displayNotchedPreferred: "优先刘海屏",
        .displayMain: "主显示器",
        .displayMouse: "鼠标所在显示器",
        .mediaProviderAutomatic: "自动",
        .mediaProviderAppleMusic: "Apple Music",
        .mediaProviderSpotify: "Spotify",
        .permissionGranted: "已授权",
        .permissionNotGranted: "未授权",
        .permissionRequestedOnMediaUse: "用到媒体时再请求",
        .diagnosticOK: "正常",
        .diagnosticWarning: "警告",
        .diagnosticFailed: "失败",
        .weatherClear: "晴",
        .weatherPartlyCloudy: "多云",
        .weatherFog: "雾",
        .weatherDrizzle: "小雨",
        .weatherRain: "雨",
        .weatherSnow: "雪",
        .weatherThunderstorm: "雷雨",
        .weatherGeneric: "天气",
        .menuOpenNotch: "打开刘海面板",
        .menuCloseNotch: "关闭刘海面板",
        .menuPinNotch: "固定刘海面板",
        .menuUnpinNotch: "取消固定刘海面板",
        .mainMenuHide: "隐藏 %@",
        .mainMenuHideOthers: "隐藏其他",
        .mainMenuShowAll: "全部显示",
        .mainMenuEdit: "编辑",
        .mainMenuUndo: "撤销",
        .mainMenuRedo: "重做",
        .mainMenuCut: "剪切",
        .mainMenuCopy: "拷贝",
        .mainMenuPaste: "粘贴",
        .mainMenuSelectAll: "全选",
        .mainMenuWindow: "窗口",
        .mainMenuMinimize: "最小化",
        .mainMenuCloseWindow: "关闭窗口",
        .menuSettings: "设置",
        .menuClipboardHistory: "剪贴板历史",
        .settingShowLyrics: "显示歌词",
        .settingLyricsOffset: "歌词快慢",
        .settingMenuBarLyrics: "在其他显示器的菜单栏显示歌词",
        .settingLyricsOffsetDetail: "歌词比演唱慢就往右调，快就往左调。",
        .settingShowLyricsDetail: "会把歌名、歌手和时长发到网易云音乐、QQ 音乐和 LRCLIB 查询歌词。",
        .menuShowOnboarding: "显示新手引导",
        .menuDownloadUpdate: "下载更新",
        .menuQuit: "退出",
        .tabGeneral: "通用",
        .tabDiagnostics: "诊断",
        .tabMenuBar: "菜单栏",
        .settingMenuBarHiding: "收起菜单栏图标",
        .settingMenuBarHidingDetail: "鼠标移到菜单栏右侧停一下，图标就会展开；离开 3 秒后自动收起。",
        .settingMenuBarHidingUnavailable: "需要 macOS 27 或更新的系统。",
        .settingMenuBarHidingLimits: "收起期间，系统也会藏起专注模式、正在播放等部分自带图标；装在“应用程序”文件夹以外的应用无法常驻。想点时钟打开通知中心，先在菜单栏上停一下。",
        .settingMenuBarRevealShortcut: "展开 / 收起快捷键",
        .sectionMenuBarAlwaysShown: "常驻显示",
        .settingMenuBarAlwaysShownDetail: "默认全部收起；想一直看到哪个应用的图标，就打开哪个。时钟、Wi‑Fi、电池、控制中心始终显示。",
        .sectionMenuBarSystemIcons: "系统图标",
        .menuBarSystemIconInputMenu: "输入法",
        .menuBarSystemIconSearch: "搜索",
        .sectionMenuBarApps: "菜单栏应用",
        .sectionMenuBarOtherApps: "其他正在运行的应用",
        .menuBarAppNotRunning: "未运行",
        .sectionModules: "模块",
        .sectionApplication: "应用",
        .quitApp: "退出 Eave",
        .settingShowDockIcon: "显示 Dock 图标",
        .settingShowMenuBarIcon: "显示菜单栏图标",
        .settingMenuBarIconHiddenDetail: "要回到设置，从“应用程序”或聚焦搜索再次打开 Eave。",
        .settingMenuBarIconBlockedDetail: "macOS 没有允许这个图标显示。请在“系统设置 → 菜单栏”里打开 Eave。",
        .openMenuBarSettings: "打开菜单栏设置",
        .sectionLyrics: "歌词",
        .sectionNotch: "刘海",
        .settingDisplay: "显示器",
        .settingWingWidth: "两侧宽度",
        .settingExpandedWidth: "展开宽度",
        .settingExpandedHeight: "展开高度",
        .settingTopOffset: "顶部偏移",
        .sectionBehavior: "行为",
        .settingHoverOpen: "悬停打开延迟",
        .settingHoverClose: "移开关闭延迟",
        .settingLaunchAtLogin: "登录时启动",
        .settingSwipeOpenClose: "滑动打开和关闭",
        .settingSwipeMediaControls: "滑动控制媒体",
        .settingShortcut: "快捷键",
        .sectionClipboard: "剪贴板",
        .settingRecordTextHistory: "记录剪贴板历史",
        .settingProtectSensitiveText: "跳过密码和密钥",
        .clearHistory: "清空历史",
        .sectionLiveActivities: "刘海提示",
        .settingMediaChanges: "切歌",
        .settingVolume: "音量",
        .soundOutput: "声音输出",
        .volumeUnavailable: "音量不可用",
        .settingBrightness: "亮度",
        .settingPower: "电源",
        .settingBluetooth: "蓝牙",
        .sectionPermissions: "权限",
        .permissionCalendar: "日历",
        .permissionAutomation: "自动化",
        .permissionLocation: "位置",
        .permissionAccessibility: "辅助功能（快捷键粘贴）",
        .diagnosticsOverall: "总体",
        .exportDiagnostics: "导出诊断",
        .diagnosticWindow: "窗口",
        .noDiagnosticsYet: "暂无诊断",
        .sectionUpdates: "更新",
        .checkNow: "立即检查",
        .status: "状态",
        .downloadUpdate: "下载更新",
        .download: "下载",
        .onboardingIntro: "常用功能都在刘海周围，悬停、按快捷键或在触控板上滑动都能打开。",
        .onboardingPermissionsTitle: "权限只问一次",
        .onboardingPermissionsBody: "macOS 每项权限只会询问一次，之后不会重复弹窗。",
        .onboardingCalendarDescription: "在“今日”面板显示接下来的日程。",
        .onboardingAutomationDescription: "控制“音乐”、Spotify 和支持的浏览器的播放。",
        .onboardingLocationDescription: "在“今日”面板显示本地天气。",
        .onboardingPermissionsSkipNote: "所有权限都可以先跳过，之后再授权。",
        .skip: "跳过",
        .back: "返回",
        .next: "下一步",
        .finish: "完成",
        .grant: "授权",
        .grantAccess: "授权访问",
        .emptyNoModulesTitle: "未启用模块",
        .emptyNoModulesMessage: "到设置里打开至少一个模块。",
        .emptyNothingPlayingTitle: "没有播放内容",
        .emptyNothingPlayingMessage: "在任意应用中开始播放。",
        .emptyClipboardTitle: "剪贴板历史为空",
        .emptyClipboardMessage: "复制的内容会显示在这里。",
        .clipboardImage: "图片",
        .clipboardPinned: "已置顶",
        .clipboardRecent: "最近",
        .clipboardCopied: "已复制",
        .recordingOff: "记录已关闭",
        .turnOn: "开启",
        .pin: "置顶",
        .unpin: "取消置顶",
        .copy: "复制",
        .delete: "删除",
        .emptyShelfTitle: "还没有暂存的文件",
        .emptyShelfMessage: "把文件拖到这里，或点“添加”。",
        .add: "添加",
        .addFiles: "添加文件",
        .remove: "移除",
        .reveal: "在访达中显示",
        .emptyColorsTitle: "没有保存的颜色",
        .pickColor: "取色",
        .weatherUnavailableLocationOff: "天气不可用：定位已关闭",
        .weatherRefreshing: "正在获取天气",
        .weatherTemporarilyUnavailable: "天气暂不可用",
        .weatherRetryingLater: "稍后自动重试",
        .weatherRequestTimedOut: "天气请求超时",
        .calendarAccessOff: "日历访问已关闭",
        .noMoreEventsToday: "今天没有其他日程了",
        .calendarFallback: "日历",
        .stop: "停止",
        .start: "开始",
        .timerMinutes: "%d 分钟",
        .timerEndsAt: "%@ 结束",
        .eventInMinutes: "%d 分钟后",
        .shelfItemCount: "暂存了 %d 项",
        .shelfRemoveAll: "全部移除",
        .shelfDropHere: "拖到这里",
        .colorRecent: "最近取过的颜色",
        .colorCopyHex: "复制 HEX",
        .dragToMove: "拖动以移动",
        .openSourceApp: "打开 %@",
        .justNow: "刚刚",
        .timerEndsLabel: "结束于",
        .timerDragHint: "拖动、滑动或点击刻度尺来调整时间。",
        .shelfAirDropAll: "全部 AirDrop",
        .shelfAirDropHint: "把文件拖到这里发送",
        .clipboardAllHistory: "全部历史",
        .clipboardFilterAll: "全部",
        .clipboardFilterText: "文本",
        .clipboardFilterLink: "链接",
        .clipboardFilterCode: "代码",
        .clipboardFilterColor: "颜色",
        .clipboardFilterFile: "文件",
        .clipboardFilesMissing: "文件已不在原处",
        .clipboardNewerPage: "上一页",
        .clipboardOlderPage: "下一页",
        .clipboardCombine: "组成一组",
        .clipboardCopyGroup: "复制整组",
        .clipboardCopyAsRowDetail: "到表格里粘贴一次，从左到右填满一行",
        .clipboardCopyAsColumnDetail: "到表格里粘贴一次，从上到下填满一列",
        .clipboardUnnamedGroup: "未命名的组",
        .clipboardUseGroup: "用这组",
        .clipboardUseGroupDetail: "组的快捷键改为从这组取内容",
        .clipboardCurrentGroup: "当前组",
        .clipboardGroupPasteHint: "%@ 依次粘贴",
        .clipboardGroupCopyHint: "%@ 依次复制",
        .settingClipboardGroupShortcut: "粘贴当前组的快捷键",
        .clipboardRenameGroup: "命名",
        .clipboardGroupNamePlaceholder: "给这组起个名字",
        .clipboardAddToGroup: "加入这组",
        .clipboardCopyAsRow: "填一行",
        .clipboardCopyAsColumn: "填一列",
        .clipboardUngroup: "拆开",
        .clipboardRemoveFromGroup: "移出这组",
        .clipboardMoveUp: "上移",
        .clipboardMoveDown: "下移",
        .clipboardFilterGroup: "粘贴组",
        .clipboardFoldGroups: "收起粘贴组",
        .clipboardUnfoldGroups: "展开粘贴组",
        .clipboardGroupCopiedStep: "已复制 %d/%d",
        .clipboardCharacterCount: "共 %d 字",
        .clipboardKeepOpen: "保持显示，切到其他窗口也不收起",
        .clipboardStopKeepingOpen: "取消保持显示",
        .clipboardAllowDirectPaste: "允许直接粘贴",
        .clipboardAllowDirectPasteDetail: "允许后，⌥⌘1–9 会在当前应用里直接粘贴置顶条目；未允许时只复制。",
        .quickPasteNeedsAccessTitle: "已复制，但没能直接粘贴",
        .quickPasteNeedsAccessMessage: "按 ⌘V 就能粘贴。想一步粘贴，需要允许 Eave 控制“%@”。只允许这一个应用就够了，不要选择解除全部保护。",
        .quickPasteCopyOnly: "以后都只复制",
        .quickPasteAllowThisApp: "允许这个应用",
        .clipboardSearch: "搜索剪贴板",
        .clipboardNoMatches: "没有匹配的内容",
        .clipboardToday: "今天",
        .clipboardEarlier: "更早",
        .clipboardClearUnpinned: "清除未置顶",
        .clipboardItemCount: "%d 条",
        .recordingOn: "正在记录",
        .close: "关闭",
        .timerRemaining: "剩余",
        .mediaAudioOnlySubtitle: "正在播放声音",
        .mediaAudioOnlyHint: "这个应用没有公开播放信息，无法在这里控制播放。",
        .mediaNotControllableHint: "系统的播放控制现在归另一个应用，请到这个应用里操作。",
        .mediaSwitchSource: "切换到 %@",
        .mediaSourceSwitcherHint: "有多个应用在播放。点图标或左右拖动封面来切换，播放控制只作用于当前显示的应用。",
        .shortcutRecorderHelp: "点击后按下新的快捷键，Esc 取消。",
        .shortcutClear: "关闭快捷键",
        .shortcutNeedsModifier: "需要包含 ⌘、⌥ 或 ⌃",
        .shortcutPressKeys: "请按下快捷键…",
        .shortcutNone: "未设置",
        .settingClipboardSidebarShortcut: "历史侧边栏快捷键",
        .settingClipboardSidebarAutoHide: "历史侧边栏靠边隐藏，悬停展开",
        .statsDiskSpace: "可用空间",
        .statsDiskSpaceTooltip: "启动磁盘的剩余空间；下方的条显示已用比例。",
        .calendarBackToToday: "回到今天",
        .calendarNoEventsOnDay: "这一天没有日程",
        .timerPaused: "已暂停",
        .settingClipboardSidebarEdge: "停靠位置",
        .edgeLeft: "左侧",
        .edgeRight: "右侧",
        .clipboardSidebarDragHint: "拖动可停靠到屏幕左侧或右侧",
        .settingLanguage: "语言",
        .languageSystem: "跟随系统",
        .timerMinuteUnit: "分钟",
        .timerDuration: "时长",
        .timerPause: "暂停",
        .timerResume: "继续",
        .previous: "上一首",
        .playPause: "播放 / 暂停",
        .nowPlayingNext: "下一首",
        .charging: "充电中",
        .onBattery: "使用电池",
        .connected: "已连接",
        .disconnected: "已断开",
        .bluetoothDevice: "蓝牙设备",
        .updateNoFeed: "未检查",
        .updateChecking: "检查中",
        .updateCurrent: "已是最新",
        .updateAvailable: "有新版本 %@",
        .updateFailed: "失败",
        .updateNoFeedDetail: "还没有检查过更新",
        .updateCheckingDetail: "正在检查新版本",
        .updateCurrentDetail: "没有发现新版本",
        .downloadIdle: "空闲",
        .downloadSaved: "已保存 %@",
        .updateDownloaded: "更新已下载",
        .updateOpenedInstruction: "已打开 %@。将 Eave 拖到“应用程序”即可完成安装。",
        .updateSavedInstruction: "已将 %@ 保存到“下载”。打开它，然后将 Eave 拖到“应用程序”即可完成安装。",
        .okButton: "好",
        .timerCompleteTitle: "计时结束",
        .timerCompleteBody: "计时器时间到了。",
        .untitledEvent: "未命名日程",
        .allDay: "全天",
        .diagnosticNotchPanelActive: "刘海面板已启用",
        .diagnosticNotchPanelHidden: "刘海面板已隐藏",
        .diagnosticCPUAndMemory: "CPU %d%%，内存 %d%%",
        .diagnosticTextEntries: "%d 条文本",
        .diagnosticClipboardPaused: "未开启剪贴板记录",
        .diagnosticFiles: "%d 个文件",
        .diagnosticCalendarPermissionDenied: "未授予日历权限",
        .diagnosticUpcomingEvents: "%d 个即将开始的日程",
        .diagnosticWeatherNotRefreshed: "打开「今日」时自动刷新",
        .diagnosticShortcutNotRegistered: "快捷键未注册",
        .diagnosticShortcutControllerUnavailable: "快捷键控制器不可用",
        .diagnosticAudioVisualizer: "音频可视化",
        .diagnosticAudioSynthetic: "跟随音乐节奏的模拟效果",
        .bluetoothUnknown: "未知",
        .diagnosticVolumeHUD: "音量提示",
        .diagnosticBrightnessHUD: "亮度提示",
        .diagnosticPowerHUD: "电源提示",
        .diagnosticBluetoothHUD: "蓝牙连接提示",
        .diagnosticDiskStats: "磁盘读写",
        .diagnosticGPUStats: "GPU 占用",
        .diagnosticCPUTemperature: "CPU 温度",
        .diagnosticTurnedOff: "已关闭",
        .diagnosticStarting: "正在启动…",
        .diagnosticWorking: "正常工作",
        .diagnosticNoOutputDevice: "没有声音输出设备",
        .diagnosticVolumeReadOnly: "当前输出设备不提供音量",
        .diagnosticBrightnessUnavailable: "当前显示器无法读取亮度",
        .diagnosticPowerUnavailable: "无法读取电源状态",
        .diagnosticNotMeasured: "尚未读取",
        .diagnosticDiskUnavailable: "这台 Mac 无法读取磁盘读写",
        .diagnosticGPUUnavailable: "这台 Mac 无法读取 GPU 占用",
        .diagnosticTemperatureUnavailable: "这台 Mac 无法读取温度",
        .diagnosticTemperatureValue: "%d °C",
        .diagnosticClipboardSkippedSensitive: "已跳过疑似密码或密钥的文本",
        .updateUnpublished: "暂无发布版本",
        .updateUnpublishedDetail: "更新源上还没有可下载的正式版本",
        .updateFeedHTTPError: "更新源返回错误（HTTP %d）",
        .updateFeedUnreadable: "更新源的内容无法识别",
        .bluetoothUnavailable: "不可用",
        .bluetoothConnectedDeviceSingular: "1 个已连接设备",
        .bluetoothConnectedDevicePlural: "%d 个已连接设备"
    ]
}
