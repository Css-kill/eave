import CoreGraphics
import Testing
@testable import NotchCommandCenterCore

@Suite("Menu bar reveal")
struct MenuBarRevealPolicyTests {
    /// Feeds the same pointer state from `from` to `to` in 0.01 s steps.
    private func hold(_ state: inout MenuBarRevealState, from: Double, to: Double,
                      zone: Bool = false, bar: Bool = false, menu: Bool = false) {
        var now = from
        while now <= to + 1e-9 {
            state.update(now: now, inRevealZone: zone, inMenuBar: bar || zone, menuOpen: menu)
            now += 0.01
        }
    }

    @Test("resting on the reveal zone shows the icons after 0.3 seconds")
    func dwell() {
        var state = MenuBarRevealState()
        hold(&state, from: 0, to: 0.29, zone: true)
        #expect(!state.isRevealed)
        hold(&state, from: 0.3, to: 0.3, zone: true)
        #expect(state.isRevealed)
    }

    @Test("leaving the zone before the dwell starts it over")
    func dwellRestarts() {
        var state = MenuBarRevealState()
        hold(&state, from: 0, to: 0.2, zone: true)
        hold(&state, from: 0.21, to: 0.25)
        hold(&state, from: 0.26, to: 0.5, zone: true)
        #expect(!state.isRevealed)
        hold(&state, from: 0.51, to: 0.56, zone: true)
        #expect(state.isRevealed)
    }

    @Test("the icons stay while the pointer is on the bar and go 3 seconds after it leaves")
    func collapse() {
        var state = MenuBarRevealState()
        hold(&state, from: 0, to: 0.3, zone: true)
        hold(&state, from: 0.31, to: 10, bar: true)
        #expect(state.isRevealed)
        hold(&state, from: 10.01, to: 12.9)
        #expect(state.isRevealed)
        hold(&state, from: 12.91, to: 13.02)
        #expect(!state.isRevealed)
    }

    @Test("an open menu keeps the icons, and the 3 seconds start again once it closes")
    func openMenu() {
        var state = MenuBarRevealState()
        hold(&state, from: 0, to: 0.3, zone: true)
        hold(&state, from: 0.31, to: 20, menu: true)
        #expect(state.isRevealed)
        hold(&state, from: 20.01, to: 22.9)
        #expect(state.isRevealed)
        hold(&state, from: 22.91, to: 23.05)
        #expect(!state.isRevealed)
    }

    @Test("the shortcut shows the icons at once and tucks them away again")
    func toggle() {
        var state = MenuBarRevealState()
        state.toggle(now: 5)
        #expect(state.isRevealed)
        hold(&state, from: 5, to: 7.9)
        #expect(state.isRevealed)
        hold(&state, from: 7.91, to: 8.05)
        #expect(!state.isRevealed)

        state.toggle(now: 9)
        state.toggle(now: 9.5)
        #expect(!state.isRevealed)
    }

    @Test("a panel hanging from an external display's menu bar counts as open")
    func externalPanel() {
        // Main display 1169 tall with a 37 point bar; an external one above it,
        // whose top is 1080 points higher in window coordinates, with a 24 point bar.
        let bottoms = MenuBarMenuDetector.menuBarBottoms(
            screens: [(frame: CGRect(x: 0, y: 0, width: 1800, height: 1169), menuBarHeight: 37),
                      (frame: CGRect(x: 0, y: 1169, width: 1920, height: 1080), menuBarHeight: 24)]
        )
        #expect(bottoms == [37, -1080 + 24])
        let panel = MenuBarWindowInfo(ownerPID: 2, layer: 25, bounds: CGRect(x: 600, y: -1056, width: 300, height: 400))
        #expect(MenuBarMenuDetector.isMenuOpen([panel], ownPID: 1, menuBarBottoms: bottoms))
        let popover = MenuBarWindowInfo(ownerPID: 2, layer: 25, bounds: CGRect(x: 1300, y: 42, width: 300, height: 400))
        #expect(MenuBarMenuDetector.isMenuOpen([popover], ownPID: 1, menuBarBottoms: [37]))
    }

    @Test("a menu bar that hides itself still has its height")
    func autoHiddenBar() {
        #expect(MenuBarRevealZone.barHeight(frameMaxY: 1169, visibleMaxY: 1130, safeAreaTop: 37, statusBarThickness: 24) == 39)
        #expect(MenuBarRevealZone.barHeight(frameMaxY: 1169, visibleMaxY: 1169, safeAreaTop: 37, statusBarThickness: 24) == 37)
        #expect(MenuBarRevealZone.barHeight(frameMaxY: 1080, visibleMaxY: 1080, safeAreaTop: 0, statusBarThickness: 24) == 24)
    }

    @Test("the reveal zone is the menu bar right of the notch, or the right half without one")
    func zone() {
        let notched = CGRect(x: 0, y: 0, width: 1800, height: 1169)
        #expect(MenuBarRevealZone.contains(CGPoint(x: 1200, y: 1160), screenFrame: notched, menuBarHeight: 37, rightAreaMinX: 1000))
        #expect(!MenuBarRevealZone.contains(CGPoint(x: 900, y: 1160), screenFrame: notched, menuBarHeight: 37, rightAreaMinX: 1000))
        #expect(!MenuBarRevealZone.contains(CGPoint(x: 1200, y: 1100), screenFrame: notched, menuBarHeight: 37, rightAreaMinX: 1000))
        #expect(MenuBarRevealZone.inMenuBar(CGPoint(x: 100, y: 1160), screenFrame: notched, menuBarHeight: 37))

        let external = CGRect(x: 1800, y: 0, width: 1920, height: 1080)
        #expect(MenuBarRevealZone.contains(CGPoint(x: 3000, y: 1070), screenFrame: external, menuBarHeight: 24, rightAreaMinX: nil))
        #expect(!MenuBarRevealZone.contains(CGPoint(x: 2000, y: 1070), screenFrame: external, menuBarHeight: 24, rightAreaMinX: nil))
    }

    @Test("a menu or a panel hanging from the menu bar counts as open, a window does not")
    func menuDetector() {
        func open(_ window: MenuBarWindowInfo) -> Bool {
            MenuBarMenuDetector.isMenuOpen([window], ownPID: 1, menuBarBottoms: [37])
        }
        #expect(open(MenuBarWindowInfo(ownerPID: 2, layer: 101, bounds: CGRect(x: 500, y: 300, width: 200, height: 300))))
        #expect(open(MenuBarWindowInfo(ownerPID: 2, layer: 25, bounds: CGRect(x: 1300, y: 37, width: 300, height: 400))))
        #expect(!open(MenuBarWindowInfo(ownerPID: 1, layer: 25, bounds: CGRect(x: 1300, y: 37, width: 300, height: 400))))
        #expect(!open(MenuBarWindowInfo(ownerPID: 2, layer: 0, bounds: CGRect(x: 0, y: 37, width: 1000, height: 800))))
    }
}
