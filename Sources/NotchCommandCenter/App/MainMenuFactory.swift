import AppKit
import NotchCommandCenterCore

/// The app's main menu. Eave builds its windows in code, and AppKit only
/// delivers ⌘W, ⌘Q, ⌘M and the editing shortcuts through matching main-menu
/// items, so without this menu those keys do nothing. It is visible in the
/// menu bar only while the Dock icon is shown.
@MainActor
enum MainMenuFactory {
    static func make(settingsTarget: AnyObject?, settingsAction: Selector?) -> NSMenu {
        let main = NSMenu()
        let appName = ProductText.text(.appName)

        let app = submenu(appName, in: main)
        if let settingsAction {
            let settings = app.addItem(withTitle: ProductText.text(.menuSettings) + "…", action: settingsAction, keyEquivalent: ",")
            settings.target = settingsTarget
            app.addItem(.separator())
        }
        app.addItem(withTitle: ProductText.text(.mainMenuHide, appName), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        app.addItem(withTitle: ProductText.text(.mainMenuHideOthers), action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
            .keyEquivalentModifierMask = [.command, .option]
        app.addItem(withTitle: ProductText.text(.mainMenuShowAll), action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: ProductText.text(.quitApp), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        let edit = submenu(ProductText.text(.mainMenuEdit), in: main)
        edit.addItem(withTitle: ProductText.text(.mainMenuUndo), action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: ProductText.text(.mainMenuRedo), action: Selector(("redo:")), keyEquivalent: "z")
            .keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: ProductText.text(.mainMenuCut), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: ProductText.text(.mainMenuCopy), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: ProductText.text(.mainMenuPaste), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: ProductText.text(.mainMenuSelectAll), action: #selector(NSResponder.selectAll(_:)), keyEquivalent: "a")

        let window = submenu(ProductText.text(.mainMenuWindow), in: main)
        window.addItem(withTitle: ProductText.text(.mainMenuMinimize), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        window.addItem(withTitle: ProductText.text(.mainMenuCloseWindow), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")

        return main
    }

    private static func submenu(_ title: String, in main: NSMenu) -> NSMenu {
        let item = main.addItem(withTitle: title, action: nil, keyEquivalent: "")
        let menu = NSMenu(title: title)
        item.submenu = menu
        return menu
    }
}
