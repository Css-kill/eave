import AppKit
import Testing
@testable import NotchCommandCenter

@MainActor
@Suite("Main menu")
struct MainMenuFactoryTests {
    /// AppKit routes ⌘W, ⌘Q and the editing shortcuts through the main menu,
    /// so each needs an item with the standard action.
    @Test("standard shortcuts reach their standard actions")
    func standardShortcuts() {
        let menu = MainMenuFactory.make(settingsTarget: nil, settingsAction: nil)
        let items = menu.items.flatMap { $0.submenu?.items ?? [] }
        func action(for key: String, modifiers: NSEvent.ModifierFlags = .command) -> Selector? {
            items.first { $0.keyEquivalent == key && $0.keyEquivalentModifierMask == modifiers }?.action
        }

        #expect(action(for: "w") == #selector(NSWindow.performClose(_:)))
        #expect(action(for: "m") == #selector(NSWindow.performMiniaturize(_:)))
        #expect(action(for: "q") == #selector(NSApplication.terminate(_:)))
        #expect(action(for: "h") == #selector(NSApplication.hide(_:)))
        #expect(action(for: "c") == #selector(NSText.copy(_:)))
        #expect(action(for: "v") == #selector(NSText.paste(_:)))
        #expect(action(for: "x") == #selector(NSText.cut(_:)))
        #expect(action(for: "a") == #selector(NSResponder.selectAll(_:)))
        #expect(action(for: "z") == Selector(("undo:")))
        #expect(action(for: "z", modifiers: [.command, .shift]) == Selector(("redo:")))
    }
}
