import AppKit
import NotchCommandCenterCore
import SwiftUI

/// One click-through panel per other display, holding the lyric capsule in
/// the middle of its menu bar. `update()` is cheap when nothing changed and
/// is called on display, settings and notch-panel moves.
@MainActor
final class MenuBarLyricsController {
    private let model: AppModel
    /// The display the notch panel is on now, as its host placed it.
    private let panelScreen: () -> NSScreen?
    private let geometryService = ScreenGeometryService()
    private var panels: [UInt32: (panel: NSPanel, slot: MenuBarLyricsSlot)] = [:]

    init(model: AppModel, panelScreen: @escaping () -> NSScreen?) {
        self.model = model
        self.panelScreen = panelScreen
    }

    func update() {
        guard MenuBarLyricsLayout.isEnabled(model.settings) else {
            closeAll()
            return
        }

        // Where the panel is, not where the settings would put it now: the
        // two differ between moves (the mouse policy moves it only on the
        // next surface or app change).
        let panelScreenID = (panelScreen() ?? geometryService.targetScreen(settings: model.settings)).flatMap(Self.displayID(of:))
        let all = NSScreen.screens.enumerated().compactMap { index, screen -> MenuBarLyricsScreen? in
            guard let id = Self.displayID(of: screen) else { return nil }
            return MenuBarLyricsScreen(
                id: id,
                minX: Double(screen.frame.minX),
                width: Double(screen.frame.width),
                maxY: Double(screen.frame.maxY),
                visibleMaxY: Double(screen.visibleFrame.maxY),
                hasNotch: geometryService.notchGeometry(on: screen).hasNotch,
                isPrimary: index == 0
            )
        }
        var targets: [UInt32: MenuBarLyricsSlot] = [:]
        for screen in MenuBarLyricsLayout.screens(all, panelScreenID: panelScreenID, separateSpaces: NSScreen.screensHaveSeparateSpaces) {
            if let slot = MenuBarLyricsLayout.slot(on: screen) {
                targets[screen.id] = slot
            }
        }

        for (id, entry) in panels where targets[id] == nil {
            entry.panel.close()
            panels[id] = nil
        }
        for (id, slot) in targets {
            if let entry = panels[id] {
                guard entry.slot != slot else { continue }
                place(entry.panel, in: slot)
                panels[id] = (entry.panel, slot)
            } else {
                panels[id] = (makePanel(slot: slot), slot)
            }
        }
    }

    private func closeAll() {
        for entry in panels.values {
            entry.panel.close()
        }
        panels.removeAll()
    }

    private func makePanel(slot: MenuBarLyricsSlot) -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.level = .statusBar
        // Every Space, but not full-screen ones: no `.fullScreenAuxiliary`.
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.contentView = NSHostingView(rootView: MenuBarLyricsView(
            model: model,
            capsuleHeight: CGFloat(slot.capsuleHeight),
            maxWidth: CGFloat(slot.width)
        ))
        place(panel, in: slot)
        panel.orderFrontRegardless()
        return panel
    }

    private func place(_ panel: NSPanel, in slot: MenuBarLyricsSlot) {
        if let host = panel.contentView as? NSHostingView<MenuBarLyricsView> {
            host.rootView = MenuBarLyricsView(
                model: model,
                capsuleHeight: CGFloat(slot.capsuleHeight),
                maxWidth: CGFloat(slot.width)
            )
        }
        panel.setFrame(NSRect(x: slot.x, y: slot.y, width: slot.width, height: slot.height), display: true)
    }

    private static func displayID(of screen: NSScreen) -> UInt32? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }
}
