import Foundation

/// Which side of the screen the clipboard sidebar docks to.
public enum SidebarEdge: String, Codable, CaseIterable, Identifiable, Sendable {
    case left
    case right

    public var id: String { rawValue }

    public var displayName: String {
        ProductText.text(self == .left ? .edgeLeft : .edgeRight)
    }

    /// The side a sidebar dropped at `pointerX` snaps to: whichever half of
    /// the screen the pointer is in.
    public static func nearest(pointerX: Double, screenMinX: Double, screenMaxX: Double) -> SidebarEdge {
        pointerX < (screenMinX + screenMaxX) / 2 ? .left : .right
    }
}
