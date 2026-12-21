import AppKit
import NotchCommandCenterCore

@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    private let model: AppModel
    private let openSettings: () -> Void
    private let openOnboarding: () -> Void
    private let statusItem: NSStatusItem
    private var blockedCheck: Task<Void, Never>?

    /// `statusBar` is the system one except in tests, which keep out of the
    /// real menu bar.
    init(
        model: AppModel,
        statusBar: NSStatusBar = .system,
        openSettings: @escaping () -> Void,
        openOnboarding: @escaping () -> Void
    ) {
        self.model = model
        self.openSettings = openSettings
        self.openOnboarding = openOnboarding
        self.statusItem = statusBar.statusItem(withLength: NSStatusItem.squareLength)
        super.init()
        configureStatusItem()
        applySettings(model.settings)
        // Back from System Settings, where the icon may have been allowed.
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(checkIfBlocked),
            name: NSApplication.didBecomeActiveNotification,
            object: nil
        )
    }

    var isIconVisible: Bool { statusItem.isVisible }

    /// Hidden from Settings. Opening Eave again brings Settings back, so the
    /// icon can always be turned on again.
    func applySettings(_ settings: AppSettings) {
        if statusItem.isVisible != settings.showMenuBarIcon {
            statusItem.isVisible = settings.showMenuBarIcon
        }
        checkIfBlocked()
    }

    /// Since macOS 26 the menu bar settings can refuse an app's icon. The item
    /// still says it is visible, but its window never gets a height.
    static func isBlockedBySystem(isVisible: Bool, buttonWindowFrame: NSRect) -> Bool {
        isVisible && buttonWindowFrame.height == 0
    }

    /// Looks after a moment, as macOS places the icon some time after it is
    /// created, shown or allowed.
    @objc private func checkIfBlocked() {
        blockedCheck?.cancel()
        blockedCheck = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, let self, let window = statusItem.button?.window else { return }
            let isBlocked = Self.isBlockedBySystem(isVisible: statusItem.isVisible, buttonWindowFrame: window.frame)
            if model.isMenuBarIconBlocked != isBlocked {
                model.isMenuBarIconBlocked = isBlocked
            }
        }
    }

    private func configureStatusItem() {
        if let button = statusItem.button {
            button.image = StatusBarIconFactory.appIcon()
            button.imagePosition = .imageOnly
            button.title = ""
            button.toolTip = ProductText.text(.appName)
            button.setAccessibilityLabel(ProductText.text(.appName))
        }
        statusItem.menu = makeMenu()
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(NSMenuItem(title: ProductText.text(.menuOpenNotch), action: #selector(toggleNotch), keyEquivalent: " "))
        menu.addItem(NSMenuItem(title: ProductText.text(.menuPinNotch), action: #selector(togglePin), keyEquivalent: "p"))
        // The clipboard is not a panel tab, so its sidebar needs a way in
        // besides the shortcut, which can be turned off.
        menu.addItem(NSMenuItem(title: ProductText.text(.menuClipboardHistory), action: #selector(toggleClipboardHistory), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: ProductText.text(.menuSettings), action: #selector(showSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem(title: ProductText.text(.menuShowOnboarding), action: #selector(showOnboarding), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: ProductText.text(.menuDownloadUpdate), action: #selector(downloadUpdate), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: ProductText.text(.menuQuit), action: #selector(quit), keyEquivalent: "q"))
        menu.items.forEach { $0.target = self }
        return menu
    }

    @objc private func toggleClipboardHistory() {
        model.toggleClipboardSidebar()
    }

    func refreshLanguage() {
        statusItem.menu = makeMenu()
    }

    func menuWillOpen(_ menu: NSMenu) {
        menu.item(at: 0)?.title = model.isExpanded ? ProductText.text(.menuCloseNotch) : ProductText.text(.menuOpenNotch)
        menu.item(at: 1)?.title = model.isPinned ? ProductText.text(.menuUnpinNotch) : ProductText.text(.menuPinNotch)
        let updateItemIndex = 6
        if case .available = model.updates.status {
            menu.item(at: updateItemIndex)?.isHidden = false
            menu.item(at: updateItemIndex)?.title = "\(ProductText.text(.downloadUpdate)) \(model.updates.status.displayName)"
        } else {
            menu.item(at: updateItemIndex)?.isHidden = true
        }
    }

    @objc private func toggleNotch() {
        model.handle(.shortcutToggle)
    }

    @objc private func togglePin() {
        model.togglePinned()
    }

    @objc private func showSettings() {
        openSettings()
    }

    @objc private func showOnboarding() {
        openOnboarding()
    }

    @objc private func downloadUpdate() {
        model.updates.downloadAvailable()
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
    }
}
