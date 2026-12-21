import Foundation

/// A display as the menu bar lyrics see it.
public struct MenuBarLyricsScreen: Equatable, Sendable {
    /// `NSScreenNumber`.
    public var id: UInt32
    public var minX: Double
    public var width: Double
    /// `frame.maxY`.
    public var maxY: Double
    /// `visibleFrame.maxY`: below the menu bar when it shows.
    public var visibleMaxY: Double
    public var hasNotch: Bool
    /// First in `NSScreen.screens`: the one with the menu bar when
    /// displays share Spaces.
    public var isPrimary: Bool

    public init(id: UInt32, minX: Double, width: Double, maxY: Double, visibleMaxY: Double, hasNotch: Bool, isPrimary: Bool) {
        self.id = id
        self.minX = minX
        self.width = width
        self.maxY = maxY
        self.visibleMaxY = visibleMaxY
        self.hasNotch = hasNotch
        self.isPrimary = isPrimary
    }

    /// Zero when the menu bar is hidden.
    var menuBarHeight: Double {
        max(0, maxY - visibleMaxY)
    }
}

/// Where the lyric capsule's window goes, in AppKit screen coordinates.
public struct MenuBarLyricsSlot: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double
    public var capsuleHeight: Double

    public init(x: Double, y: Double, width: Double, height: Double, capsuleHeight: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
        self.capsuleHeight = capsuleHeight
    }
}

/// The current lyric line in the middle of other displays' menu bars,
/// where wide screens have nothing, so it covers no work.
public enum MenuBarLyricsLayout {
    public static let maximumWidthRatio = 0.4
    public static let maximumWidth = 600.0
    /// Above and below the capsule inside the menu bar.
    public static let capsuleInset = 2.0

    public static func isEnabled(_ settings: AppSettings) -> Bool {
        settings.isEnabled(.media) && settings.lyricsEnabled && settings.menuBarLyricsEnabled
    }

    /// The displays that get a capsule: not the one with the notch panel
    /// (its panel has lyrics), not a notched one (the notch is where the
    /// capsule would go), and only those whose menu bar shows.
    public static func screens(_ all: [MenuBarLyricsScreen], panelScreenID: UInt32?, separateSpaces: Bool) -> [MenuBarLyricsScreen] {
        all.filter { screen in
            screen.id != panelScreenID
                && !screen.hasNotch
                && screen.menuBarHeight > 0
                && (separateSpaces || screen.isPrimary)
        }
    }

    public static func slot(on screen: MenuBarLyricsScreen) -> MenuBarLyricsSlot? {
        let height = screen.menuBarHeight
        guard height > 0 else { return nil }
        let width = min(screen.width * maximumWidthRatio, maximumWidth)
        return MenuBarLyricsSlot(
            x: screen.minX + (screen.width - width) / 2,
            y: screen.visibleMaxY,
            width: width,
            height: height,
            capsuleHeight: height - capsuleInset * 2
        )
    }
}
