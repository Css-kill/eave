public enum FeatureID: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case media
    case stats
    case today
    case timer
    case clipboard
    case fileShelf
    case colorPicker

    public var id: String { rawValue }

    /// Whether the feature is a tab in the expanded panel. The clipboard is
    /// not: its history lives in the sidebar.
    public var isPanelModule: Bool {
        self != .clipboard
    }

    public var displayName: String {
        displayName(language: .current)
    }

    public func displayName(language: ProductLanguage) -> String {
        switch self {
        case .media:
            return ProductText.text(.featureMedia, language: language)
        case .stats:
            return ProductText.text(.featureStats, language: language)
        case .today:
            return ProductText.text(.featureToday, language: language)
        case .timer:
            return ProductText.text(.featureTimer, language: language)
        case .clipboard:
            return ProductText.text(.featureClipboard, language: language)
        case .fileShelf:
            return ProductText.text(.featureFiles, language: language)
        case .colorPicker:
            return ProductText.text(.featureColor, language: language)
        }
    }

    public static var defaultEnabledModules: Set<FeatureID> {
        Set([.media, .stats, .today, .timer, .fileShelf])
    }

    public static var defaultModuleOrder: [FeatureID] {
        [.media, .stats, .today, .timer, .fileShelf]
    }

    public static var configurableModules: [FeatureID] {
        defaultModuleOrder + [.colorPicker]
    }
}

public struct NotchDimensions: Codable, Equatable, Sendable {
    public var closedWidth: Double
    public var closedHeight: Double
    public var expandedWidth: Double
    public var expandedHeight: Double
    public var topOffset: Double
    public var wingWidth: Double

    enum CodingKeys: String, CodingKey {
        case closedWidth
        case closedHeight
        case expandedWidth
        case expandedHeight
        case topOffset
        case wingWidth
    }

    public init(
        closedWidth: Double = 210,
        closedHeight: Double = 34,
        expandedWidth: Double = 560,
        expandedHeight: Double = 230,
        topOffset: Double = 0,
        wingWidth: Double = NotchDimensions.defaultWingWidth
    ) {
        self.closedWidth = closedWidth
        self.closedHeight = closedHeight
        self.expandedWidth = expandedWidth
        self.expandedHeight = expandedHeight
        self.topOffset = topOffset
        self.wingWidth = wingWidth
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.closedWidth = try container.decodeIfPresent(Double.self, forKey: .closedWidth) ?? 210
        self.closedHeight = try container.decodeIfPresent(Double.self, forKey: .closedHeight) ?? 34
        self.expandedWidth = try container.decodeIfPresent(Double.self, forKey: .expandedWidth) ?? 560
        self.expandedHeight = try container.decodeIfPresent(Double.self, forKey: .expandedHeight) ?? 230
        self.topOffset = try container.decodeIfPresent(Double.self, forKey: .topOffset) ?? 0
        self.wingWidth = try container.decodeIfPresent(Double.self, forKey: .wingWidth) ?? NotchDimensions.defaultWingWidth
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(closedWidth, forKey: .closedWidth)
        try container.encode(closedHeight, forKey: .closedHeight)
        try container.encode(expandedWidth, forKey: .expandedWidth)
        try container.encode(expandedHeight, forKey: .expandedHeight)
        try container.encode(topOffset, forKey: .topOffset)
        try container.encode(wingWidth, forKey: .wingWidth)
    }

    /// How far each side of the closed notch reaches while it shows an
    /// activity (the app icon and level bars, a timer, …).
    public static let defaultWingWidth: Double = 64
    public static let wingWidthRange: ClosedRange<Double> = 48...120
    public static let expandedWidthRange: ClosedRange<Double> = 500...640
    public static let expandedHeightRange: ClosedRange<Double> = 200...280
    public static let topOffsetRange: ClosedRange<Double> = 0...8

    public func compactedForCommandSurface(
        maxExpandedWidth: Double = 580,
        maxExpandedHeight: Double = 220
    ) -> NotchDimensions {
        NotchDimensions(
            closedWidth: closedWidth,
            closedHeight: closedHeight,
            expandedWidth: min(expandedWidth, maxExpandedWidth),
            expandedHeight: min(expandedHeight, maxExpandedHeight),
            topOffset: topOffset,
            wingWidth: wingWidth
        )
    }

    public func normalizedForNotchSurface() -> NotchDimensions {
        NotchDimensions(
            closedWidth: closedWidth.clamped(to: 180...260),
            closedHeight: closedHeight.clamped(to: 30...40),
            expandedWidth: expandedWidth.clamped(to: Self.expandedWidthRange),
            expandedHeight: expandedHeight.clamped(to: Self.expandedHeightRange),
            topOffset: topOffset.clamped(to: Self.topOffsetRange),
            wingWidth: wingWidth.clamped(to: Self.wingWidthRange)
        )
    }

    public func migratedForNotchMerge() -> NotchDimensions {
        var copy = self
        copy.topOffset = 0
        if copy.expandedWidth <= 620 {
            copy.expandedWidth = 560
        }
        if copy.expandedHeight <= 246 {
            copy.expandedHeight = 230
        }
        return copy
    }
}

public enum ShortcutModifier: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case option
    case control
    case command
    case shift

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .option:
            return "Option"
        case .control:
            return "Control"
        case .command:
            return "Command"
        case .shift:
            return "Shift"
        }
    }
}

public struct ShortcutMapping: Codable, Equatable, Hashable, Identifiable, Sendable {
    public var keyEquivalent: String
    public var displayName: String
    public var modifiers: Set<ShortcutModifier>

    public var id: String {
        ([keyEquivalent] + modifiers.map(\.rawValue).sorted()).joined(separator: "-")
    }

    public static let optionSpace = ShortcutMapping(
        keyEquivalent: "Space",
        displayName: "Option-Space",
        modifiers: [.option]
    )
    public static let controlSpace = ShortcutMapping(
        keyEquivalent: "Space",
        displayName: "Control-Space",
        modifiers: [.control]
    )
    /// Opens the clipboard history sidebar.
    public static let optionCommandV = ShortcutMapping(
        keyEquivalent: "V",
        displayName: "Option-Command-V",
        modifiers: [.option, .command]
    )
    /// Pastes the current clipboard group's next item.
    public static let optionCommand0 = ShortcutMapping(
        keyEquivalent: "0",
        displayName: "⌥⌘0",
        modifiers: [.option, .command]
    )
    /// Pastes the pinned clipboard entry with this number.
    public static func pinnedPaste(slot: Int) -> ShortcutMapping {
        ShortcutMapping(keyEquivalent: "\(slot)", displayName: "⌥⌘\(slot)", modifiers: [.option, .command])
    }

    public static let optionN = ShortcutMapping(
        keyEquivalent: "N",
        displayName: "Option-N",
        modifiers: [.option]
    )

    /// A shortcut recorded from a key press. Needs Command, Option or
    /// Control so it cannot swallow ordinary typing.
    public static func recorded(keyName: String, modifiers: Set<ShortcutModifier>) -> ShortcutMapping? {
        guard ShortcutKeyCatalog.keyCode(for: keyName) != nil else { return nil }
        guard !modifiers.intersection([.command, .option, .control]).isEmpty else { return nil }
        var mapping = ShortcutMapping(keyEquivalent: keyName, displayName: "", modifiers: modifiers)
        mapping.displayName = mapping.symbolDisplay
        return mapping
    }

    /// The shortcut as the menu bar shows it, e.g. "⌥⌘V".
    public var symbolDisplay: String {
        let order: [(ShortcutModifier, String)] = [(.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
        let prefix = order.filter { modifiers.contains($0.0) }.map(\.1).joined()
        let key = keyEquivalent.lowercased() == "space" ? "Space" : keyEquivalent.uppercased()
        return prefix + key
    }

    public static var selectableMappings: [ShortcutMapping] {
        [.optionSpace, .controlSpace, .optionN]
    }

    enum CodingKeys: String, CodingKey {
        case keyEquivalent
        case displayName
        case modifiers
    }

    public init(
        keyEquivalent: String = "Space",
        displayName: String = "Option-Space",
        modifiers: Set<ShortcutModifier> = [.option]
    ) {
        self.keyEquivalent = keyEquivalent
        self.displayName = displayName
        self.modifiers = modifiers
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.keyEquivalent = try container.decodeIfPresent(String.self, forKey: .keyEquivalent) ?? Self.optionSpace.keyEquivalent
        self.displayName = try container.decodeIfPresent(String.self, forKey: .displayName) ?? Self.optionSpace.displayName
        self.modifiers = try container.decodeIfPresent(Set<ShortcutModifier>.self, forKey: .modifiers)
            ?? Self.legacyModifiers(from: displayName)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(keyEquivalent, forKey: .keyEquivalent)
        try container.encode(displayName, forKey: .displayName)
        try container.encode(modifiers, forKey: .modifiers)
    }

    private static func legacyModifiers(from displayName: String) -> Set<ShortcutModifier> {
        let normalized = displayName.lowercased()
        var modifiers: Set<ShortcutModifier> = []
        for modifier in ShortcutModifier.allCases where normalized.contains(modifier.rawValue) {
            modifiers.insert(modifier)
        }
        return modifiers.isEmpty ? optionSpace.modifiers : modifiers
    }
}

public enum DisplayPolicy: String, CaseIterable, Codable, Identifiable, Sendable {
    case notchedPreferred
    case main
    case mouse

    public var id: String { rawValue }

    public var displayName: String {
        displayName(language: .current)
    }

    public func displayName(language: ProductLanguage) -> String {
        switch self {
        case .notchedPreferred:
            return ProductText.text(.displayNotchedPreferred, language: language)
        case .main:
            return ProductText.text(.displayMain, language: language)
        case .mouse:
            return ProductText.text(.displayMouse, language: language)
        }
    }
}

public struct AppSettings: Codable, Equatable, Sendable {
    public var enabledModules: Set<FeatureID>
    public var dimensions: NotchDimensions
    public var displayPolicy: DisplayPolicy
    public var menuBarOverlayAnchorXRatio: Double?
    public var hoverOpenDelay: Double
    public var hoverCloseDelay: Double
    public var shortcut: ShortcutMapping
    public var launchAtLogin: Bool
    public var showDockIcon: Bool
    public var showMenuBarIcon: Bool
    public var updateFeedURL: String?
    public var mediaProviderPreference: MediaProviderPreference
    public var clipboardMonitoringEnabled: Bool
    public var protectSensitiveClipboardContent: Bool
    public var gesturesEnabled: Bool
    public var mediaSwipeGesturesEnabled: Bool
    /// Looks lyrics up online by song name, artist and length.
    public var lyricsEnabled: Bool
    /// Seconds to show lyrics early (negative: late), for players whose
    /// reported position runs behind the music.
    public var lyricsOffset: Double
    public static let lyricsOffsetRange: ClosedRange<Double> = -3...3
    /// The current line in the menu bar of every other display.
    public var menuBarLyricsEnabled: Bool
    public var hudMediaEnabled: Bool
    public var hudVolumeEnabled: Bool
    public var hudBrightnessEnabled: Bool
    public var hudPowerEnabled: Bool
    public var hudBluetoothEnabled: Bool
    public var realAudioVisualizerEnabled: Bool
    public var hasCompletedOnboarding: Bool
    /// Opens the clipboard history sidebar; `nil` turns the shortcut off.
    public var clipboardSidebarShortcut: ShortcutMapping? = .optionCommandV
    /// Pastes the current clipboard group's next item; `nil` turns it off.
    public var clipboardGroupShortcut: ShortcutMapping? = .optionCommand0
    /// Keeps the sidebar tucked against the screen edge, opening on hover.
    public var clipboardSidebarAutoHide = true
    /// Leaves only the heading of the sidebar's groups, so what was copied
    /// last is close to the top.
    public var clipboardGroupsFolded = false
    public var languagePreference: LanguagePreference = .system
    public var clipboardSidebarEdge: SidebarEdge = .right
    /// The display the sidebar was last docked on; `nil` is the main one.
    public var clipboardSidebarDisplayID: UInt32?
    /// Tucks away menu bar icons of apps not in `menuBarAlwaysShown` until
    /// the pointer rests on the menu bar.
    public var menuBarHidingEnabled = false
    /// Bundle identifiers whose icons stay in the menu bar, in the order added.
    public var menuBarAlwaysShown: [String] = []
    /// Shows or tucks away the icons; `nil` leaves it unset.
    public var menuBarRevealShortcut: ShortcutMapping?

    enum CodingKeys: String, CodingKey {
        case menuBarHidingEnabled
        case menuBarAlwaysShown
        case menuBarRevealShortcut
        case languagePreference
        case clipboardSidebarEdge
        case clipboardSidebarDisplayID
        case clipboardSidebarShortcut
        case clipboardSidebarShortcutDisabled
        case clipboardGroupShortcut
        case clipboardGroupShortcutDisabled
        case clipboardSidebarAutoHide
        case clipboardGroupsFolded
        case enabledModules
        case dimensions
        case displayPolicy
        case menuBarOverlayAnchorXRatio
        case nonNotchedHorizontalPosition
        case hoverOpenDelay
        case hoverCloseDelay
        case shortcut
        case launchAtLogin
        case showDockIcon
        case showMenuBarIcon
        case updateFeedURL
        case mediaProviderPreference
        case clipboardMonitoringEnabled
        case protectSensitiveClipboardContent
        case gesturesEnabled
        case mediaSwipeGesturesEnabled
        case lyricsEnabled
        case lyricsOffset
        case menuBarLyricsEnabled
        case hudMediaEnabled
        case hudVolumeEnabled
        case hudBrightnessEnabled
        case hudPowerEnabled
        case hudBluetoothEnabled
        case realAudioVisualizerEnabled
        case hasCompletedOnboarding
    }

    public static let defaultUpdateFeedURL = "https://github.com/Css-kill/eave/releases/latest/download/release.json"

    /// The feed to check for updates: the user-provided URL, or the built-in
    /// default so release builds receive updates without manual setup.
    public var resolvedUpdateFeedURL: String {
        let trimmed = updateFeedURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? Self.defaultUpdateFeedURL : trimmed
    }

    public static var `default`: AppSettings {
        AppSettings(
            enabledModules: FeatureID.defaultEnabledModules,
            dimensions: NotchDimensions(),
            displayPolicy: .notchedPreferred,
            menuBarOverlayAnchorXRatio: nil,
            hoverOpenDelay: 0.03,
            hoverCloseDelay: 0.18,
            shortcut: ShortcutMapping(),
            launchAtLogin: false,
            showDockIcon: false,
            showMenuBarIcon: true,
            updateFeedURL: nil,
            mediaProviderPreference: .automatic,
            clipboardMonitoringEnabled: false,
            protectSensitiveClipboardContent: true,
            gesturesEnabled: true,
            mediaSwipeGesturesEnabled: true,
            lyricsEnabled: true,
            lyricsOffset: 0,
            menuBarLyricsEnabled: true,
            hudMediaEnabled: false,
            hudVolumeEnabled: true,
            hudBrightnessEnabled: false,
            hudPowerEnabled: true,
            hudBluetoothEnabled: true,
            realAudioVisualizerEnabled: false,
            hasCompletedOnboarding: false
        )
    }

    public init(
        enabledModules: Set<FeatureID>,
        dimensions: NotchDimensions,
        displayPolicy: DisplayPolicy = .notchedPreferred,
        menuBarOverlayAnchorXRatio: Double? = nil,
        hoverOpenDelay: Double,
        hoverCloseDelay: Double,
        shortcut: ShortcutMapping,
        launchAtLogin: Bool,
        showDockIcon: Bool = false,
        showMenuBarIcon: Bool = true,
        updateFeedURL: String? = nil,
        mediaProviderPreference: MediaProviderPreference = .automatic,
        clipboardMonitoringEnabled: Bool = false,
        protectSensitiveClipboardContent: Bool = true,
        gesturesEnabled: Bool = true,
        mediaSwipeGesturesEnabled: Bool = true,
        lyricsEnabled: Bool = true,
        lyricsOffset: Double = 0,
        menuBarLyricsEnabled: Bool = true,
        hudMediaEnabled: Bool = true,
        hudVolumeEnabled: Bool = true,
        hudBrightnessEnabled: Bool = false,
        hudPowerEnabled: Bool = true,
        hudBluetoothEnabled: Bool = true,
        realAudioVisualizerEnabled: Bool = false,
        hasCompletedOnboarding: Bool = false
    ) {
        self.enabledModules = enabledModules
        self.dimensions = dimensions
        self.displayPolicy = displayPolicy
        self.menuBarOverlayAnchorXRatio = menuBarOverlayAnchorXRatio
        self.hoverOpenDelay = hoverOpenDelay
        self.hoverCloseDelay = hoverCloseDelay
        self.shortcut = shortcut
        self.launchAtLogin = launchAtLogin
        self.showDockIcon = showDockIcon
        self.showMenuBarIcon = showMenuBarIcon
        self.updateFeedURL = updateFeedURL
        self.mediaProviderPreference = mediaProviderPreference
        self.clipboardMonitoringEnabled = clipboardMonitoringEnabled
        self.protectSensitiveClipboardContent = protectSensitiveClipboardContent
        self.gesturesEnabled = gesturesEnabled
        self.mediaSwipeGesturesEnabled = mediaSwipeGesturesEnabled
        self.lyricsEnabled = lyricsEnabled
        self.lyricsOffset = lyricsOffset.clamped(to: Self.lyricsOffsetRange)
        self.menuBarLyricsEnabled = menuBarLyricsEnabled
        self.hudMediaEnabled = hudMediaEnabled
        self.hudVolumeEnabled = hudVolumeEnabled
        self.hudBrightnessEnabled = hudBrightnessEnabled
        self.hudPowerEnabled = hudPowerEnabled
        self.hudBluetoothEnabled = hudBluetoothEnabled
        self.realAudioVisualizerEnabled = realAudioVisualizerEnabled
        self.hasCompletedOnboarding = hasCompletedOnboarding
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppSettings.default

        self.enabledModules = try Self.decodeEnabledModules(from: container, defaults: defaults.enabledModules)
        self.dimensions = try container.decodeIfPresent(NotchDimensions.self, forKey: .dimensions) ?? defaults.dimensions
        self.displayPolicy = try container.decodeIfPresent(DisplayPolicy.self, forKey: .displayPolicy) ?? defaults.displayPolicy
        self.menuBarOverlayAnchorXRatio = try container.decodeIfPresent(Double.self, forKey: .menuBarOverlayAnchorXRatio)
            ?? container.decodeIfPresent(Double.self, forKey: .nonNotchedHorizontalPosition)
        self.hoverOpenDelay = try container.decodeIfPresent(Double.self, forKey: .hoverOpenDelay) ?? defaults.hoverOpenDelay
        self.hoverCloseDelay = try container.decodeIfPresent(Double.self, forKey: .hoverCloseDelay) ?? defaults.hoverCloseDelay
        self.shortcut = try container.decodeIfPresent(ShortcutMapping.self, forKey: .shortcut) ?? defaults.shortcut
        self.launchAtLogin = try container.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? defaults.launchAtLogin
        self.showDockIcon = try container.decodeIfPresent(Bool.self, forKey: .showDockIcon) ?? defaults.showDockIcon
        self.showMenuBarIcon = try container.decodeIfPresent(Bool.self, forKey: .showMenuBarIcon) ?? defaults.showMenuBarIcon
        self.updateFeedURL = try container.decodeIfPresent(String.self, forKey: .updateFeedURL)
        self.mediaProviderPreference = try container.decodeIfPresent(MediaProviderPreference.self, forKey: .mediaProviderPreference) ?? defaults.mediaProviderPreference
        self.clipboardMonitoringEnabled = try container.decodeIfPresent(Bool.self, forKey: .clipboardMonitoringEnabled) ?? defaults.clipboardMonitoringEnabled
        self.protectSensitiveClipboardContent = try container.decodeIfPresent(Bool.self, forKey: .protectSensitiveClipboardContent) ?? defaults.protectSensitiveClipboardContent
        self.gesturesEnabled = try container.decodeIfPresent(Bool.self, forKey: .gesturesEnabled) ?? defaults.gesturesEnabled
        self.mediaSwipeGesturesEnabled = try container.decodeIfPresent(Bool.self, forKey: .mediaSwipeGesturesEnabled) ?? defaults.mediaSwipeGesturesEnabled
        self.lyricsEnabled = try container.decodeIfPresent(Bool.self, forKey: .lyricsEnabled) ?? defaults.lyricsEnabled
        self.lyricsOffset = (try container.decodeIfPresent(Double.self, forKey: .lyricsOffset) ?? defaults.lyricsOffset)
            .clamped(to: Self.lyricsOffsetRange)
        self.menuBarLyricsEnabled = try container.decodeIfPresent(Bool.self, forKey: .menuBarLyricsEnabled) ?? defaults.menuBarLyricsEnabled
        self.hudMediaEnabled = try container.decodeIfPresent(Bool.self, forKey: .hudMediaEnabled) ?? defaults.hudMediaEnabled
        self.hudVolumeEnabled = try container.decodeIfPresent(Bool.self, forKey: .hudVolumeEnabled) ?? defaults.hudVolumeEnabled
        self.hudBrightnessEnabled = try container.decodeIfPresent(Bool.self, forKey: .hudBrightnessEnabled) ?? defaults.hudBrightnessEnabled
        self.hudPowerEnabled = try container.decodeIfPresent(Bool.self, forKey: .hudPowerEnabled) ?? defaults.hudPowerEnabled
        self.hudBluetoothEnabled = try container.decodeIfPresent(Bool.self, forKey: .hudBluetoothEnabled) ?? defaults.hudBluetoothEnabled
        self.realAudioVisualizerEnabled = try container.decodeIfPresent(Bool.self, forKey: .realAudioVisualizerEnabled) ?? defaults.realAudioVisualizerEnabled
        self.hasCompletedOnboarding = try container.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? defaults.hasCompletedOnboarding
        if try container.decodeIfPresent(Bool.self, forKey: .clipboardSidebarShortcutDisabled) == true {
            self.clipboardSidebarShortcut = nil
        } else {
            self.clipboardSidebarShortcut = try container.decodeIfPresent(ShortcutMapping.self, forKey: .clipboardSidebarShortcut)
                ?? defaults.clipboardSidebarShortcut
        }
        if try container.decodeIfPresent(Bool.self, forKey: .clipboardGroupShortcutDisabled) == true {
            self.clipboardGroupShortcut = nil
        } else {
            self.clipboardGroupShortcut = try container.decodeIfPresent(ShortcutMapping.self, forKey: .clipboardGroupShortcut)
                ?? defaults.clipboardGroupShortcut
        }
        self.clipboardSidebarAutoHide = try container.decodeIfPresent(Bool.self, forKey: .clipboardSidebarAutoHide)
            ?? defaults.clipboardSidebarAutoHide
        self.clipboardGroupsFolded = try container.decodeIfPresent(Bool.self, forKey: .clipboardGroupsFolded)
            ?? defaults.clipboardGroupsFolded
        self.languagePreference = (try? container.decodeIfPresent(LanguagePreference.self, forKey: .languagePreference))
            .flatMap { $0 } ?? defaults.languagePreference
        self.clipboardSidebarEdge = (try? container.decodeIfPresent(SidebarEdge.self, forKey: .clipboardSidebarEdge))
            .flatMap { $0 } ?? defaults.clipboardSidebarEdge
        self.clipboardSidebarDisplayID = try container.decodeIfPresent(UInt32.self, forKey: .clipboardSidebarDisplayID)
        self.menuBarHidingEnabled = try container.decodeIfPresent(Bool.self, forKey: .menuBarHidingEnabled)
            ?? defaults.menuBarHidingEnabled
        self.menuBarAlwaysShown = try container.decodeIfPresent([String].self, forKey: .menuBarAlwaysShown)
            ?? defaults.menuBarAlwaysShown
        self.menuBarRevealShortcut = try container.decodeIfPresent(ShortcutMapping.self, forKey: .menuBarRevealShortcut)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(enabledModules, forKey: .enabledModules)
        try container.encode(dimensions, forKey: .dimensions)
        try container.encode(displayPolicy, forKey: .displayPolicy)
        try container.encodeIfPresent(menuBarOverlayAnchorXRatio, forKey: .menuBarOverlayAnchorXRatio)
        try container.encode(hoverOpenDelay, forKey: .hoverOpenDelay)
        try container.encode(hoverCloseDelay, forKey: .hoverCloseDelay)
        try container.encode(shortcut, forKey: .shortcut)
        try container.encodeIfPresent(clipboardSidebarShortcut, forKey: .clipboardSidebarShortcut)
        try container.encode(clipboardSidebarShortcut == nil, forKey: .clipboardSidebarShortcutDisabled)
        try container.encodeIfPresent(clipboardGroupShortcut, forKey: .clipboardGroupShortcut)
        try container.encode(clipboardGroupShortcut == nil, forKey: .clipboardGroupShortcutDisabled)
        try container.encode(clipboardSidebarAutoHide, forKey: .clipboardSidebarAutoHide)
        try container.encode(clipboardGroupsFolded, forKey: .clipboardGroupsFolded)
        try container.encode(languagePreference, forKey: .languagePreference)
        try container.encode(clipboardSidebarEdge, forKey: .clipboardSidebarEdge)
        try container.encodeIfPresent(clipboardSidebarDisplayID, forKey: .clipboardSidebarDisplayID)
        try container.encode(menuBarHidingEnabled, forKey: .menuBarHidingEnabled)
        try container.encode(menuBarAlwaysShown, forKey: .menuBarAlwaysShown)
        try container.encodeIfPresent(menuBarRevealShortcut, forKey: .menuBarRevealShortcut)
        try container.encode(launchAtLogin, forKey: .launchAtLogin)
        try container.encode(showDockIcon, forKey: .showDockIcon)
        try container.encode(showMenuBarIcon, forKey: .showMenuBarIcon)
        try container.encodeIfPresent(updateFeedURL, forKey: .updateFeedURL)
        try container.encode(mediaProviderPreference, forKey: .mediaProviderPreference)
        try container.encode(clipboardMonitoringEnabled, forKey: .clipboardMonitoringEnabled)
        try container.encode(protectSensitiveClipboardContent, forKey: .protectSensitiveClipboardContent)
        try container.encode(gesturesEnabled, forKey: .gesturesEnabled)
        try container.encode(mediaSwipeGesturesEnabled, forKey: .mediaSwipeGesturesEnabled)
        try container.encode(lyricsEnabled, forKey: .lyricsEnabled)
        try container.encode(lyricsOffset, forKey: .lyricsOffset)
        try container.encode(menuBarLyricsEnabled, forKey: .menuBarLyricsEnabled)
        try container.encode(hudMediaEnabled, forKey: .hudMediaEnabled)
        try container.encode(hudVolumeEnabled, forKey: .hudVolumeEnabled)
        try container.encode(hudBrightnessEnabled, forKey: .hudBrightnessEnabled)
        try container.encode(hudPowerEnabled, forKey: .hudPowerEnabled)
        try container.encode(hudBluetoothEnabled, forKey: .hudBluetoothEnabled)
        try container.encode(realAudioVisualizerEnabled, forKey: .realAudioVisualizerEnabled)
        try container.encode(hasCompletedOnboarding, forKey: .hasCompletedOnboarding)
    }

    public func isEnabled(_ module: FeatureID) -> Bool {
        enabledModules.contains(module)
    }

    public func isHudEnabled(for kind: TransientEventKind) -> Bool {
        switch kind {
        case .mediaTrackChanged:
            return hudMediaEnabled
        case .volumeChanged:
            return hudVolumeEnabled
        case .brightnessChanged:
            return hudBrightnessEnabled
        case .powerSourceChanged, .batteryLow:
            return hudPowerEnabled
        case .bluetoothDevice:
            return hudBluetoothEnabled
        case .clipboardGroupStep:
            return true
        }
    }

    public func shouldKeepActiveHudEvent(_ event: TransientEvent?) -> Bool {
        guard let event else { return true }
        return isHudEnabled(for: event.kind)
    }

    public mutating func setModule(_ module: FeatureID, enabled: Bool) {
        if enabled, module.isPanelModule {
            enabledModules.insert(module)
        } else {
            enabledModules.remove(module)
        }
    }

    public func normalizedForNotchSurface() -> AppSettings {
        var copy = self
        copy.dimensions = dimensions.normalizedForNotchSurface()
        if let position = menuBarOverlayAnchorXRatio, position.isFinite {
            copy.menuBarOverlayAnchorXRatio = position.clamped(to: 0...1)
        } else {
            copy.menuBarOverlayAnchorXRatio = nil
        }
        return copy
    }

    public func migratedForSmoothHoverTiming() -> AppSettings {
        var copy = self
        if copy.hoverOpenDelay.isApproximately(0.08) {
            copy.hoverOpenDelay = AppSettings.default.hoverOpenDelay
        }
        if copy.hoverCloseDelay.isApproximately(0.22) {
            copy.hoverCloseDelay = AppSettings.default.hoverCloseDelay
        }
        return copy
    }

    /// Media now shows one card per playing app, so the old single-provider
    /// picker is gone; a saved choice would hide every other app for good.
    public func migratedForSourceCards() -> AppSettings {
        var copy = self
        copy.mediaProviderPreference = .automatic
        return copy
    }

    /// Before the wing setting reached the closed notch its slider ran
    /// 70–150 with no visible effect; start everyone from the default.
    public func migratedForClosedWingSetting() -> AppSettings {
        var copy = self
        copy.dimensions.wingWidth = NotchDimensions.defaultWingWidth
        return copy
    }

    public func migratedForM6VisualRefresh() -> AppSettings {
        var copy = self
        if copy.dimensions.expandedWidth.isApproximately(620) {
            copy.dimensions.expandedWidth = AppSettings.default.dimensions.expandedWidth
        }
        if copy.dimensions.expandedHeight.isApproximately(246) {
            copy.dimensions.expandedHeight = AppSettings.default.dimensions.expandedHeight
        }
        return copy
    }

    private static func decodeEnabledModules(
        from container: KeyedDecodingContainer<CodingKeys>,
        defaults: Set<FeatureID>
    ) throws -> Set<FeatureID> {
        guard let rawValues = try container.decodeIfPresent([String].self, forKey: .enabledModules) else {
            return defaults
        }

        var migrated: Set<FeatureID> = []
        for rawValue in rawValues {
            switch rawValue {
            case "calendar", "weather":
                migrated.insert(.today)
            case "screenshot", "bluetooth", "diagnostics":
                continue
            case "clipboard":
                // Was a panel tab; the history now lives in the sidebar.
                continue
            default:
                if let feature = FeatureID(rawValue: rawValue) {
                    migrated.insert(feature)
                }
            }
        }
        return migrated.isEmpty ? defaults : migrated
    }
}

private extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double {
        min(max(self, range.lowerBound), range.upperBound)
    }

    func isApproximately(_ value: Double, tolerance: Double = 0.000_001) -> Bool {
        abs(self - value) <= tolerance
    }
}


/// Virtual key codes (ANSI layout) for the keys a shortcut may use.
public enum ShortcutKeyCatalog {
    private static let codes: [String: UInt32] = [
        "A": 0, "S": 1, "D": 2, "F": 3, "H": 4, "G": 5, "Z": 6, "X": 7, "C": 8, "V": 9,
        "B": 11, "Q": 12, "W": 13, "E": 14, "R": 15, "Y": 16, "T": 17,
        "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "9": 25, "7": 26, "8": 28, "0": 29,
        "O": 31, "U": 32, "I": 34, "P": 35, "L": 37, "J": 38, "K": 40, "N": 45, "M": 46,
        "SPACE": 49,
        "F1": 122, "F2": 120, "F3": 99, "F4": 118, "F5": 96, "F6": 97,
        "F7": 98, "F8": 100, "F9": 101, "F10": 109, "F11": 103, "F12": 111
    ]

    public static func keyCode(for keyName: String) -> UInt32? {
        codes[keyName.uppercased()]
    }

    /// The stored key name for a virtual key code, or `nil` for keys a
    /// shortcut cannot use.
    public static func keyName(for keyCode: UInt16) -> String? {
        guard let entry = codes.first(where: { $0.value == UInt32(keyCode) }) else { return nil }
        return entry.key == "SPACE" ? "Space" : entry.key
    }
}
