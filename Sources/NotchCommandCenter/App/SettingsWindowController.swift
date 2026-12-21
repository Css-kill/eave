import AppKit
import NotchCommandCenterCore
import SwiftUI

@MainActor
final class SettingsWindowController {
    private let model: AppModel
    private var window: NSWindow?

    init(model: AppModel) {
        self.model = model
    }

    func show() {
        if model.isExpanded {
            model.handle(.swipeClose)
        }

        let window = window ?? makeWindow()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }

    func makeWindow() -> NSWindow {
        let contentView = SettingsRootView(model: model).refreshesOnLanguageChange(model)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 600),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = Self.title
        window.contentView = NSHostingView(rootView: contentView)
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }

    private static var title: String {
        "\(ProductText.text(.appName)) \(ProductText.text(.menuSettings))"
    }

    func refreshLanguage() {
        window?.title = Self.title
    }
}
