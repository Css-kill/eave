import CoreGraphics
import Foundation

/// When tucked-away menu bar icons show: after the pointer rests on the
/// reveal zone, until it has been off the menu bar for a while with no menu
/// from it open.
public struct MenuBarRevealState: Equatable, Sendable {
    public static let revealDwell: TimeInterval = 0.3
    public static let collapseDelay: TimeInterval = 3

    public private(set) var isRevealed = false
    /// When the pointer arrived on the reveal zone, while tucked away.
    private var zoneEnteredAt: TimeInterval?
    /// The last moment something kept the icons up.
    private var keptAt: TimeInterval = 0

    // Steps of time added up drift by a hair; a deadline met within this counts.
    private static let tolerance: TimeInterval = 1e-6

    public init() {}

    /// Returns whether `isRevealed` changed.
    @discardableResult
    public mutating func update(now: TimeInterval, inRevealZone: Bool, inMenuBar: Bool, menuOpen: Bool) -> Bool {
        if !isRevealed {
            guard inRevealZone else {
                zoneEnteredAt = nil
                return false
            }
            let since = zoneEnteredAt ?? now
            zoneEnteredAt = since
            guard now - since >= Self.revealDwell - Self.tolerance else { return false }
            reveal(now: now)
            return true
        }
        if inMenuBar || menuOpen {
            keptAt = now
            return false
        }
        guard now - keptAt >= Self.collapseDelay - Self.tolerance else { return false }
        isRevealed = false
        zoneEnteredAt = nil
        return true
    }

    /// For the shortcut: shows the icons at once, counting toward tucking them
    /// away from now; or tucks them away at once.
    public mutating func toggle(now: TimeInterval) {
        if isRevealed {
            isRevealed = false
            zoneEnteredAt = nil
        } else {
            reveal(now: now)
        }
    }

    private mutating func reveal(now: TimeInterval) {
        isRevealed = true
        zoneEnteredAt = nil
        keptAt = now
    }
}

/// Where the pointer has to be. Screen coordinates as AppKit has them, y up.
public enum MenuBarRevealZone {
    /// The menu bar where the icons sit: right of the notch, or the right half
    /// of a screen without one.
    public static func contains(_ point: CGPoint, screenFrame: CGRect, menuBarHeight: CGFloat, rightAreaMinX: CGFloat?) -> Bool {
        inMenuBar(point, screenFrame: screenFrame, menuBarHeight: menuBarHeight)
            && point.x >= (rightAreaMinX ?? screenFrame.midX)
    }

    public static func inMenuBar(_ point: CGPoint, screenFrame: CGRect, menuBarHeight: CGFloat) -> Bool {
        point.x >= screenFrame.minX && point.x <= screenFrame.maxX
            && point.y >= screenFrame.maxY - menuBarHeight && point.y <= screenFrame.maxY
    }

    /// The menu bar's height on a screen. A menu bar that hides itself leaves
    /// the whole screen visible, yet slides down just as tall: then it is the
    /// notch's height, or the status bar's.
    public static func barHeight(frameMaxY: CGFloat, visibleMaxY: CGFloat, safeAreaTop: CGFloat, statusBarThickness: CGFloat) -> CGFloat {
        let reserved = frameMaxY - visibleMaxY
        return reserved > 0 ? reserved : max(safeAreaTop, statusBarThickness)
    }
}

/// A window on screen, as the window list gives it: bounds with y down from
/// the top of the main display. Reading these needs no permission.
public struct MenuBarWindowInfo: Equatable, Sendable {
    public var ownerPID: Int32
    public var layer: Int
    public var bounds: CGRect

    public init(ownerPID: Int32, layer: Int, bounds: CGRect) {
        self.ownerPID = ownerPID
        self.layer = layer
        self.bounds = bounds
    }
}

public enum MenuBarMenuDetector {
    /// The level of menus, a menu bar icon's included.
    private static let popUpMenuLayer = 101

    /// True while a menu, or a panel hanging from a menu bar, belongs to
    /// another app: tucking its icon away then would pull the rug from under it.
    /// `menuBarBottoms` are the bars' lower edges in window coordinates.
    public static func isMenuOpen(_ windows: [MenuBarWindowInfo], ownPID: Int32, menuBarBottoms: [CGFloat]) -> Bool {
        windows.contains { window in
            guard window.ownerPID != ownPID else { return false }
            if window.layer == popUpMenuLayer { return true }
            // A popover's arrow can leave a few points between bar and panel.
            return window.layer > 0 && menuBarBottoms.contains { bottom in
                window.bounds.minY >= bottom - 2 && window.bounds.minY <= bottom + 8
            }
        }
    }

    /// Each menu bar's lower edge in window coordinates, which run down from
    /// the top of the first screen (the one at the origin, holding the menu bar).
    public static func menuBarBottoms(screens: [(frame: CGRect, menuBarHeight: CGFloat)]) -> [CGFloat] {
        guard let primaryTop = screens.first?.frame.maxY else { return [] }
        return screens.filter { $0.menuBarHeight > 0 }.map { primaryTop - $0.frame.maxY + $0.menuBarHeight }
    }
}
