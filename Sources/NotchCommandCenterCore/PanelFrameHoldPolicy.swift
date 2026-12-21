/// The window clips the surface drawn in it. When a state change makes the
/// surface smaller, the window has to keep its size until the shell has
/// finished narrowing; shrinking it at once cuts the shell to the new size
/// in one jump and the rest of the animation plays inside the cut.
public enum PanelFrameHoldPolicy {
    public static func holdsFrame(
        from previous: NotchSurfaceState,
        to current: NotchSurfaceState,
        currentWidth: Double,
        currentHeight: Double,
        targetWidth: Double,
        targetHeight: Double
    ) -> Bool {
        guard previous != current, current != .open, current != .pinned else { return false }
        let shrinks = targetWidth < currentWidth || targetHeight < currentHeight
        let grows = targetWidth > currentWidth || targetHeight > currentHeight
        return shrinks && !grows
    }
}
