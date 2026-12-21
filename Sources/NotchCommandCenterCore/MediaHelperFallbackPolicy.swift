import Foundation

public enum MediaHelperFallbackPolicy {
    public static let unavailableInterval: TimeInterval = 15
    public static let activeInterval: TimeInterval = 5
    /// While the media page is on screen a fresh "nothing playing" answer is
    /// re-checked quickly, so playback that starts is picked up at once.
    public static let watchedUnavailableInterval: TimeInterval = 2

    public static func cacheInterval(for playbackState: PlaybackState, isWatched: Bool = false) -> TimeInterval {
        switch playbackState {
        case .playing, .paused:
            return activeInterval
        case .unavailable, .stopped:
            return isWatched ? watchedUnavailableInterval : unavailableInterval
        }
    }

    /// A cached answer as it stands `now`. A playing track keeps moving
    /// while it sits in the cache; returned as read, its position froze
    /// for the whole interval and then jumped ahead in one step.
    public static func projected(_ track: MediaTrack, cachedAt: Date, now: Date) -> MediaTrack {
        guard track.playbackState == .playing, track.duration > 0 else { return track }
        var projected = track
        let age = max(0, now.timeIntervalSince(cachedAt))
        projected.position = min(track.duration, track.position + age)
        return projected
    }
}
