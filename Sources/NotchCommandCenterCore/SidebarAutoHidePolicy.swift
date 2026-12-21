import Foundation

/// When a tucked-away sidebar slides back to the screen edge.
public enum SidebarAutoHidePolicy {
    /// Grace period after the pointer leaves a sidebar opened by hovering.
    public static let hoverCloseDelay: TimeInterval = 0.45
    /// A sidebar opened on purpose (shortcut, click) waits a little longer,
    /// so a pointer that overshoots the edge does not close it.
    public static let commandCloseDelay: TimeInterval = 0.8

    /// Closes once the pointer has been over the sidebar and stayed away for
    /// the grace period. A sidebar the pointer never reached stays out; it
    /// closes from the shortcut, Esc, or a click elsewhere.
    public static func shouldClose(
        openedByHover: Bool,
        pointerHasVisited: Bool,
        awayFor: TimeInterval?,
        isKeptOpen: Bool = false
    ) -> Bool {
        guard !isKeptOpen, pointerHasVisited, let awayFor else { return false }
        return awayFor >= (openedByHover ? hoverCloseDelay : commandCloseDelay)
    }

    /// A click elsewhere closes it, unless the pointer is still on it (a
    /// hover-opened sidebar closes when the pointer leaves).
    public static func shouldCloseOnFocusLoss(pointerIsInside: Bool, isKeptOpen: Bool) -> Bool {
        !pointerIsInside && !isKeptOpen
    }
}
