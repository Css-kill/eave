import NotchCommandCenterCore
import Testing

@Suite("Menu bar lyrics layout")
struct MenuBarLyricsLayoutTests {
    private func screen(_ id: UInt32, notch: Bool = false, primary: Bool = false, menuBar: Double = 24, width: Double = 1920) -> MenuBarLyricsScreen {
        MenuBarLyricsScreen(id: id, minX: Double(id) * 3000, width: width, maxY: 1080, visibleMaxY: 1080 - menuBar, hasNotch: notch, isPrimary: primary)
    }

    @Test("the panel's screen and notched screens get no lyrics")
    func excludesPanelAndNotch() {
        let all = [screen(1, primary: true), screen(2), screen(3, notch: true)]
        #expect(MenuBarLyricsLayout.screens(all, panelScreenID: 1, separateSpaces: true).map(\.id) == [2])
    }

    @Test("moving the panel moves the lyrics")
    func followsThePanel() {
        let all = [screen(1, primary: true), screen(2)]
        #expect(MenuBarLyricsLayout.screens(all, panelScreenID: 2, separateSpaces: true).map(\.id) == [1])
    }

    @Test("a removed display drops out")
    func unpluggedScreenDropsOut() {
        #expect(MenuBarLyricsLayout.screens([screen(1, primary: true)], panelScreenID: 1, separateSpaces: true).isEmpty)
    }

    @Test("a hidden menu bar gets no lyrics")
    func hiddenMenuBarIsSkipped() {
        let all = [screen(1, primary: true), screen(2, menuBar: 0)]
        #expect(MenuBarLyricsLayout.screens(all, panelScreenID: 1, separateSpaces: true).isEmpty)
        #expect(MenuBarLyricsLayout.slot(on: screen(2, menuBar: 0)) == nil)
    }

    @Test("without separate Spaces only the primary screen has a menu bar")
    func sharedSpacesUsePrimaryOnly() {
        let all = [screen(1, primary: true), screen(2), screen(3)]
        #expect(MenuBarLyricsLayout.screens(all, panelScreenID: 2, separateSpaces: false).map(\.id) == [1])
        #expect(MenuBarLyricsLayout.screens(all, panelScreenID: 1, separateSpaces: false).isEmpty)
    }

    @Test("the slot is centred in the menu bar and capped in width")
    func slotGeometry() throws {
        let wide = try #require(MenuBarLyricsLayout.slot(on: MenuBarLyricsScreen(id: 2, minX: 1000, width: 2560, maxY: 1440, visibleMaxY: 1415, hasNotch: false, isPrimary: false)))
        #expect(wide.width == 600)
        #expect(wide.x == 1000 + (2560 - 600) / 2)
        #expect(wide.y == 1415)
        #expect(wide.height == 25)
        #expect(wide.capsuleHeight == 21)
        let narrow = try #require(MenuBarLyricsLayout.slot(on: screen(2, width: 1280)))
        #expect(narrow.width == 512)
    }

    @Test("turning off either toggle turns menu bar lyrics off")
    func togglesGate() {
        var settings = AppSettings.default
        #expect(MenuBarLyricsLayout.isEnabled(settings))
        settings.menuBarLyricsEnabled = false
        #expect(!MenuBarLyricsLayout.isEnabled(settings))
        settings.menuBarLyricsEnabled = true
        settings.lyricsEnabled = false
        #expect(!MenuBarLyricsLayout.isEnabled(settings))
    }

    @Test("with the media module off nothing is shown, since playback is no longer read")
    func mediaModuleOffTurnsMenuBarLyricsOff() {
        var settings = AppSettings.default
        settings.setModule(.media, enabled: false)
        #expect(!MenuBarLyricsLayout.isEnabled(settings))
    }
}
