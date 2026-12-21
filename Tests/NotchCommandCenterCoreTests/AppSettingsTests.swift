import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("App settings")
struct AppSettingsTests {
    @Test("menu bar hiding is off by default and survives saving")
    func menuBarHidingDefaultsAndRoundTrip() throws {
        let defaults = AppSettings.default
        #expect(defaults.menuBarHidingEnabled == false)
        #expect(defaults.menuBarAlwaysShown == [])
        #expect(defaults.menuBarRevealShortcut == nil)

        var settings = defaults
        settings.menuBarHidingEnabled = true
        settings.menuBarAlwaysShown = ["com.tencent.xinWeChat"]
        settings.menuBarRevealShortcut = .optionCommandV
        let decoded = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))
        #expect(decoded.menuBarHidingEnabled)
        #expect(decoded.menuBarAlwaysShown == ["com.tencent.xinWeChat"])
        #expect(decoded.menuBarRevealShortcut == .optionCommandV)

        let old = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"hoverOpenDelay":0.03}"#.utf8))
        #expect(old.menuBarHidingEnabled == false)
        #expect(old.menuBarAlwaysShown == [])
        #expect(old.menuBarRevealShortcut == nil)
    }

    @Test("defaults enable the six M6 modules only")
    func defaultsEnableTheSixM6ModulesOnly() {
        let settings = AppSettings.default

        #expect(settings.enabledModules == Set<FeatureID>([
            .media,
            .stats,
            .today,
            .timer,
            .fileShelf
        ]))
        #expect(settings.isEnabled(.colorPicker) == false)
        // The clipboard lives in its sidebar, not as a tab in the panel.
        #expect(!FeatureID.configurableModules.contains(.clipboard))
        #expect(!FeatureID.clipboard.isPanelModule)
        #expect(settings.mediaProviderPreference == .automatic)
        #expect(settings.clipboardMonitoringEnabled == false)
        #expect(settings.protectSensitiveClipboardContent)
        #expect(settings.hasCompletedOnboarding == false)
        #expect(settings.gesturesEnabled)
        #expect(settings.mediaSwipeGesturesEnabled)
        #expect(settings.hudMediaEnabled == false)
        #expect(settings.hudVolumeEnabled)
        #expect(settings.hudBrightnessEnabled == false)
        #expect(settings.hudPowerEnabled)
        #expect(settings.hudBluetoothEnabled)
        #expect(settings.realAudioVisualizerEnabled == false)
        #expect(settings.showDockIcon == false)
    }

    @Test("defaults use the M6 compact expanded surface")
    func defaultsUseTheM6CompactExpandedSurface() {
        let dimensions = AppSettings.default.dimensions

        #expect(dimensions.expandedWidth == 560)
        #expect(dimensions.expandedHeight == 230)
        #expect(dimensions.topOffset == 0)
        #expect(dimensions.wingWidth == 64)
    }

    @Test("normalization clamps expanded M6 dimensions")
    func normalizationClampsExpandedM6Dimensions() {
        var settings = AppSettings.default
        settings.dimensions.expandedWidth = 700
        settings.dimensions.expandedHeight = 320

        let normalized = settings.normalizedForNotchSurface()

        #expect(normalized.dimensions.expandedWidth == 640)
        #expect(normalized.dimensions.expandedHeight == 280)

        settings.dimensions.expandedWidth = 420
        settings.dimensions.expandedHeight = 160

        let raised = settings.normalizedForNotchSurface()

        #expect(raised.dimensions.expandedWidth == 500)
        #expect(raised.dimensions.expandedHeight == 200)
    }

    @Test("normalization clamps closed wing width")
    func normalizationClampsClosedWingWidth() {
        var settings = AppSettings.default
        settings.dimensions.wingWidth = 180
        #expect(settings.normalizedForNotchSurface().dimensions.wingWidth == 120)

        settings.dimensions.wingWidth = 20
        #expect(settings.normalizedForNotchSurface().dimensions.wingWidth == 48)
    }

    @Test("the source card migration lets every playing app show again")
    func sourceCardMigrationResetsTheProviderPreference() {
        var settings = AppSettings.default
        settings.mediaProviderPreference = .spotify
        settings.hoverOpenDelay = 0.3

        let migrated = settings.migratedForSourceCards()

        #expect(migrated.mediaProviderPreference == .automatic)
        #expect(migrated.hoverOpenDelay == 0.3)
    }

    @Test("the closed wing migration resets a wing width saved before it took effect")
    func closedWingMigrationResetsOldWingWidth() {
        var settings = AppSettings.default
        settings.dimensions.wingWidth = 110
        settings.dimensions.expandedWidth = 600

        let migrated = settings.migratedForClosedWingSetting()

        #expect(migrated.dimensions.wingWidth == 64)
        #expect(migrated.dimensions.expandedWidth == 600)
    }

    @Test("normalization clamps the menu bar overlay position")
    func normalizationClampsTheMenuBarOverlayPosition() {
        var settings = AppSettings.default
        settings.menuBarOverlayAnchorXRatio = 1.4

        #expect(settings.normalizedForNotchSurface().menuBarOverlayAnchorXRatio == 1)

        settings.menuBarOverlayAnchorXRatio = -0.2
        #expect(settings.normalizedForNotchSurface().menuBarOverlayAnchorXRatio == 0)
    }

    @Test("defaults use responsive hover timing")
    func defaultsUseResponsiveHoverTiming() {
        let settings = AppSettings.default

        #expect(settings.hoverOpenDelay == 0.03)
        #expect(settings.hoverCloseDelay == 0.18)
    }

    @Test("oversized persisted dimensions can be compacted for migration")
    func oversizedPersistedDimensionsCanBeCompactedForMigration() {
        let dimensions = NotchDimensions(
            closedWidth: 210,
            closedHeight: 34,
            expandedWidth: 720,
            expandedHeight: 300,
            topOffset: 3
        )

        let compacted = dimensions.compactedForCommandSurface()

        #expect(compacted.expandedWidth == 580)
        #expect(compacted.expandedHeight == 220)
        #expect(compacted.closedWidth == 210)
        #expect(compacted.closedHeight == 34)
    }

    @Test("compact persisted dimensions migrate into the notch-merged surface")
    func compactPersistedDimensionsMigrateIntoNotchMergedSurface() {
        let dimensions = NotchDimensions(
            closedWidth: 210,
            closedHeight: 34,
            expandedWidth: 580,
            expandedHeight: 220,
            topOffset: 6
        )

        let migrated = dimensions.migratedForNotchMerge()

        #expect(migrated.expandedWidth == 560)
        #expect(migrated.expandedHeight == 230)
        #expect(migrated.topOffset == 0)
        #expect(migrated.closedWidth == 210)
        #expect(migrated.closedHeight == 34)
    }

    @Test("legacy M5 default expanded dimensions migrate to M6 compact size")
    func legacyM5DefaultExpandedDimensionsMigrateToM6CompactSize() {
        var settings = AppSettings.default
        settings.dimensions.expandedWidth = 620
        settings.dimensions.expandedHeight = 246

        let migrated = settings.migratedForM6VisualRefresh()

        #expect(migrated.dimensions.expandedWidth == 560)
        #expect(migrated.dimensions.expandedHeight == 230)
    }

    @Test("custom expanded dimensions are preserved during M6 visual migration")
    func customExpandedDimensionsArePreservedDuringM6VisualMigration() {
        var settings = AppSettings.default
        settings.dimensions.expandedWidth = 600
        settings.dimensions.expandedHeight = 240

        let migrated = settings.migratedForM6VisualRefresh()

        #expect(migrated.dimensions.expandedWidth == 600)
        #expect(migrated.dimensions.expandedHeight == 240)
    }

    @Test("legacy default hover timing migrates to smooth defaults")
    func legacyDefaultHoverTimingMigratesToSmoothDefaults() {
        var settings = AppSettings.default
        settings.hoverOpenDelay = 0.08
        settings.hoverCloseDelay = 0.22

        let migrated = settings.migratedForSmoothHoverTiming()

        #expect(migrated.hoverOpenDelay == AppSettings.default.hoverOpenDelay)
        #expect(migrated.hoverCloseDelay == AppSettings.default.hoverCloseDelay)
    }

    @Test("custom hover timing is preserved during smooth timing migration")
    func customHoverTimingIsPreservedDuringSmoothTimingMigration() {
        var settings = AppSettings.default
        settings.hoverOpenDelay = 0.12
        settings.hoverCloseDelay = 0.3

        let migrated = settings.migratedForSmoothHoverTiming()

        #expect(migrated.hoverOpenDelay == 0.12)
        #expect(migrated.hoverCloseDelay == 0.3)
    }

    @Test("module toggles preserve explicit disabled state")
    func moduleTogglesPreserveDisabledState() {
        var settings = AppSettings.default

        settings.setModule(.timer, enabled: false)

        #expect(settings.isEnabled(.timer) == false)
        #expect(settings.isEnabled(.media))
    }

    @Test("HUD toggles gate transient event families")
    func hudTogglesGateTransientEventFamilies() {
        var settings = AppSettings.default

        #expect(settings.isHudEnabled(for: .mediaTrackChanged(.sample(title: "Song"))) == false)
        #expect(settings.isHudEnabled(for: .volumeChanged(level: 0.5, muted: false)))
        #expect(settings.isHudEnabled(for: .brightnessChanged(level: 0.5)) == false)
        #expect(settings.isHudEnabled(for: .powerSourceChanged(isCharging: true, percentage: 0.8)))
        #expect(settings.isHudEnabled(for: .batteryLow(percentage: 0.08)))
        #expect(settings.isHudEnabled(for: .bluetoothDevice(name: "AirPods", connected: true, batteryLevel: nil)))

        settings.hudMediaEnabled = false
        settings.hudVolumeEnabled = false
        settings.hudBrightnessEnabled = true
        settings.hudPowerEnabled = false
        settings.hudBluetoothEnabled = false

        #expect(settings.isHudEnabled(for: .mediaTrackChanged(.sample(title: "Song"))) == false)
        #expect(settings.isHudEnabled(for: .volumeChanged(level: 0.5, muted: false)) == false)
        #expect(settings.isHudEnabled(for: .brightnessChanged(level: 0.5)))
        #expect(settings.isHudEnabled(for: .powerSourceChanged(isCharging: true, percentage: 0.8)) == false)
        #expect(settings.isHudEnabled(for: .batteryLow(percentage: 0.08)) == false)
        #expect(settings.isHudEnabled(for: .bluetoothDevice(name: "AirPods", connected: true, batteryLevel: nil)) == false)
    }

    @Test("HUD toggles drop disallowed active events")
    func hudTogglesDropDisallowedActiveEvents() {
        var settings = AppSettings.default
        let volumeEvent = TransientEvent.volume(level: 0.5, muted: false)
        let brightnessEvent = TransientEvent.brightness(level: 0.5)
        let batteryEvent = TransientEvent.batteryLow(percentage: 0.08)

        #expect(settings.shouldKeepActiveHudEvent(nil))
        #expect(settings.shouldKeepActiveHudEvent(volumeEvent))
        #expect(settings.shouldKeepActiveHudEvent(brightnessEvent) == false)
        #expect(settings.shouldKeepActiveHudEvent(batteryEvent))

        settings.hudVolumeEnabled = false
        settings.hudBrightnessEnabled = true
        settings.hudPowerEnabled = false

        #expect(settings.shouldKeepActiveHudEvent(volumeEvent) == false)
        #expect(settings.shouldKeepActiveHudEvent(brightnessEvent))
        #expect(settings.shouldKeepActiveHudEvent(batteryEvent) == false)
    }

    @Test("defaults prefer the notched display but keep display policy configurable")
    func defaultsPreferNotchedDisplayButKeepDisplayPolicyConfigurable() {
        var settings = AppSettings.default

        #expect(settings.displayPolicy == .notchedPreferred)

        settings.displayPolicy = .mouse

        #expect(settings.displayPolicy == .mouse)
    }

    @Test("decodes older settings JSON with defaults for newly added fields")
    func decodesOlderSettingsJSONWithDefaultsForNewlyAddedFields() throws {
        let data = """
        {
          "enabledModules": ["media", "stats"],
          "dimensions": {
            "closedWidth": 210,
            "closedHeight": 34,
            "expandedWidth": 660,
            "expandedHeight": 250,
            "topOffset": 3
          },
          "displayPolicy": "main",
          "hoverOpenDelay": 0.1,
          "hoverCloseDelay": 0.2,
          "shortcut": {
            "keyEquivalent": "Space",
            "displayName": "Option-Space"
          },
          "launchAtLogin": true
        }
        """.data(using: .utf8)!

        let settings = try JSONDecoder().decode(AppSettings.self, from: data)

        #expect(settings.enabledModules == Set<FeatureID>([.media, .stats]))
        #expect(settings.displayPolicy == .main)
        #expect(settings.launchAtLogin)
        #expect(settings.updateFeedURL == nil)
        #expect(settings.mediaProviderPreference == .automatic)
        #expect(settings.clipboardMonitoringEnabled == false)
        #expect(settings.protectSensitiveClipboardContent)
        #expect(settings.dimensions.wingWidth == AppSettings.default.dimensions.wingWidth)
        #expect(settings.gesturesEnabled)
        #expect(settings.mediaSwipeGesturesEnabled)
        #expect(settings.hudMediaEnabled == false)
        #expect(settings.hudVolumeEnabled)
        #expect(settings.hudBrightnessEnabled == false)
        #expect(settings.hudPowerEnabled)
        #expect(settings.hudBluetoothEnabled)
        #expect(settings.realAudioVisualizerEnabled == false)
        #expect(settings.hasCompletedOnboarding == false)
        #expect(settings.showDockIcon == false)
    }

    @Test("dock icon visibility setting round trips")
    func dockIconVisibilitySettingRoundTrips() throws {
        var settings = AppSettings.default
        settings.showDockIcon = true

        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)

        #expect(decoded.showDockIcon)
    }

    @Test("menu bar icon shows by default, also for settings saved before the option existed")
    func menuBarIconShowsByDefault() throws {
        #expect(AppSettings.default.showMenuBarIcon)
        var older = try JSONSerialization.jsonObject(with: JSONEncoder().encode(AppSettings.default)) as! [String: Any]
        older.removeValue(forKey: "showMenuBarIcon")
        let decoded = try JSONDecoder().decode(AppSettings.self, from: JSONSerialization.data(withJSONObject: older))
        #expect(decoded.showMenuBarIcon)
    }

    @Test("hiding the menu bar icon is remembered")
    func hiddenMenuBarIconRoundTrips() throws {
        var settings = AppSettings.default
        settings.showMenuBarIcon = false
        let decoded = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))
        #expect(decoded.showMenuBarIcon == false)
    }

    @Test("M5 enabled modules decode with deleted modules dropped and today migrated")
    func m5EnabledModulesDecodeWithDeletedModulesDroppedAndTodayMigrated() throws {
        let data = """
        {
          "enabledModules": [
            "media",
            "stats",
            "calendar",
            "weather",
            "timer",
            "clipboard",
            "fileShelf",
            "screenshot",
            "bluetooth",
            "diagnostics",
            "colorPicker"
          ],
          "dimensions": {
            "closedWidth": 210,
            "closedHeight": 34,
            "expandedWidth": 620,
            "expandedHeight": 246,
            "topOffset": 0
          },
          "displayPolicy": "notchedPreferred",
          "hoverOpenDelay": 0.03,
          "hoverCloseDelay": 0.18,
          "shortcut": {
            "keyEquivalent": "Space",
            "displayName": "Option-Space"
          },
          "launchAtLogin": false
        }
        """.data(using: .utf8)!

        let settings = try JSONDecoder().decode(AppSettings.self, from: data)

        #expect(settings.enabledModules == Set<FeatureID>([
            .media,
            .stats,
            .today,
            .timer,
            .fileShelf,
            .colorPicker
        ]))
    }

    @Test("a clipboard tab saved by an older version is dropped")
    func storedClipboardTabIsDropped() throws {
        let data = #"{"enabledModules": ["media", "clipboard", "timer"]}"#.data(using: .utf8)!

        var settings = try JSONDecoder().decode(AppSettings.self, from: data)

        #expect(settings.enabledModules == [.media, .timer])
        settings.setModule(.clipboard, enabled: true)
        #expect(!settings.isEnabled(.clipboard))
    }

    @Test("deleted-only enabled modules fall back to M6 defaults")
    func deletedOnlyEnabledModulesFallBackToM6Defaults() throws {
        let data = """
        {
          "enabledModules": ["screenshot", "bluetooth", "diagnostics"],
          "dimensions": {
            "closedWidth": 210,
            "closedHeight": 34,
            "expandedWidth": 620,
            "expandedHeight": 246,
            "topOffset": 0
          },
          "displayPolicy": "notchedPreferred",
          "hoverOpenDelay": 0.03,
          "hoverCloseDelay": 0.18,
          "shortcut": {
            "keyEquivalent": "Space",
            "displayName": "Option-Space"
          },
          "launchAtLogin": false
        }
        """.data(using: .utf8)!

        let settings = try JSONDecoder().decode(AppSettings.self, from: data)

        #expect(settings.enabledModules == AppSettings.default.enabledModules)
    }

    @Test("lyrics are shown by default")
    func lyricsAreOnByDefault() {
        #expect(AppSettings.default.lyricsEnabled)
    }

    @Test("settings saved before lyrics existed decode with lyrics on")
    func olderSettingsDecodeWithLyricsOn() throws {
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(AppSettings.default)) as? [String: Any])
        object.removeValue(forKey: "lyricsEnabled")
        let data = try JSONSerialization.data(withJSONObject: object)
        #expect(try JSONDecoder().decode(AppSettings.self, from: data).lyricsEnabled)
    }

    @Test("menu bar lyrics are on by default, also for older settings")
    func menuBarLyricsDefaultOn() throws {
        #expect(AppSettings.default.menuBarLyricsEnabled)
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(AppSettings.default)) as? [String: Any])
        object.removeValue(forKey: "menuBarLyricsEnabled")
        let data = try JSONSerialization.data(withJSONObject: object)
        #expect(try JSONDecoder().decode(AppSettings.self, from: data).menuBarLyricsEnabled)
    }

    @Test("lyric timing starts unadjusted and stays within three seconds")
    func lyricsOffsetDefaultsAndClamps() throws {
        #expect(AppSettings.default.lyricsOffset == 0)
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(AppSettings.default)) as? [String: Any])
        object["lyricsOffset"] = 9
        let data = try JSONSerialization.data(withJSONObject: object)
        #expect(try JSONDecoder().decode(AppSettings.self, from: data).lyricsOffset == 3)
        object.removeValue(forKey: "lyricsOffset")
        #expect(try JSONDecoder().decode(AppSettings.self, from: JSONSerialization.data(withJSONObject: object)).lyricsOffset == 0)
    }
}

private extension MediaTrack {
    static func sample(title: String) -> MediaTrack {
        MediaTrack(
            title: title,
            artist: "Artist",
            album: "Album",
            duration: 180,
            position: 20,
            playbackState: .playing,
            sourceName: "Music"
        )
    }
}
