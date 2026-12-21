import AppKit
import Testing
@testable import NotchCommandCenter
import NotchCommandCenterCore

@MainActor
@Suite("Menu bar icon", .serialized)
struct MenuBarControllerTests {
    @Test("the icon follows the setting, at launch and when it changes")
    func iconFollowsSetting() {
        var settings = AppSettings.default
        settings.showMenuBarIcon = false
        let model = AppModel.preview(settings: settings, pasteboard: NSPasteboard.withUniqueName())
        let controller = MenuBarController(model: model, statusBar: NSStatusBar(), openSettings: {}, openOnboarding: {})
        #expect(controller.isIconVisible == false)

        settings.showMenuBarIcon = true
        controller.applySettings(settings)
        #expect(controller.isIconVisible)

        settings.showMenuBarIcon = false
        controller.applySettings(settings)
        #expect(controller.isIconVisible == false)
    }

    @Test("macOS refusing the icon is told apart from showing it and from hiding it in Settings", arguments: [
        // Frames measured on macOS 27.3.
        (true, NSRect(x: 0, y: 0, width: 38, height: 0), true),
        (true, NSRect(x: 1226, y: 1130, width: 38, height: 39), false),
        (false, NSRect(x: 0, y: -39, width: 38, height: 39), false),
        (false, NSRect(x: 0, y: 0, width: 38, height: 0), false),
    ])
    func blockedBySystem(isVisible: Bool, frame: NSRect, isBlocked: Bool) {
        #expect(MenuBarController.isBlockedBySystem(isVisible: isVisible, buttonWindowFrame: frame) == isBlocked)
    }
}
