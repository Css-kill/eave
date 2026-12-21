import AppKit
import Testing
@testable import NotchCommandCenter
import NotchCommandCenterCore

@MainActor
@Suite("Settings window")
struct SettingsWindowTests {
    @Test("other windows can cover Settings")
    func settingsIsAnOrdinaryWindow() {
        let model = AppModel.preview(settings: .default, pasteboard: NSPasteboard.withUniqueName())
        #expect(SettingsWindowController(model: model).makeWindow().level == .normal)
    }
}

@MainActor
@Suite("Settings menu bar page")
struct SettingsMenuBarPageTests {
    @Test("the menu bar page sits before Diagnostics and has a title")
    func menuBarTabExists() {
        let tabs = SettingsTab.allCases
        let index = tabs.firstIndex(of: .menuBar)
        #expect(index != nil)
        #expect(index.map { tabs[$0 + 1] } == .diagnostics)
        #expect(!SettingsTab.menuBar.title.isEmpty)
    }
}
