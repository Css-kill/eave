public enum MediaRefreshPolicy {
    public static let idleInterval = 15
    public static let hiddenInterval = 60

    public static func shouldRefresh(
        tick: Int,
        mediaEnabled: Bool,
        isVisible: Bool,
        isExpanded: Bool,
        selectedModule: FeatureID,
        playbackState: PlaybackState
    ) -> Bool {
        guard mediaEnabled, tick > 0 else { return false }
        if isExpanded, selectedModule == .media {
            return true
        }
        if playbackState == .playing || playbackState == .paused {
            return true
        }

        let interval = isVisible ? idleInterval : hiddenInterval
        return tick == 1 || tick % interval == 0
    }
}
