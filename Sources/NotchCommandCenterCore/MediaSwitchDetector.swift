import Foundation

public struct MediaSwitchDetector: Sendable {
    private var lastIdentity: String?

    public init() {}

    public mutating func update(from previous: MediaTrack, to current: MediaTrack) -> MediaTrack? {
        guard let currentIdentity = Self.identity(for: current) else {
            lastIdentity = nil
            return nil
        }

        let previousIdentity = Self.identity(for: previous) ?? lastIdentity
        lastIdentity = currentIdentity

        let didSwitchTrack = previousIdentity != nil && previousIdentity != currentIdentity
        let didChangePlaybackState = previousIdentity == currentIdentity
            && Self.shouldAnnouncePlaybackChange(from: previous.playbackState, to: current.playbackState)

        return didSwitchTrack || didChangePlaybackState ? current : nil
    }

    public static func identity(for track: MediaTrack) -> String? {
        guard track.playbackState != .unavailable else { return nil }

        let title = track.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title != MediaTrack.unavailable.title else { return nil }

        let artist = track.artist.trimmingCharacters(in: .whitespacesAndNewlines)
        let album = track.album.trimmingCharacters(in: .whitespacesAndNewlines)
        let source = track.sourceName.trimmingCharacters(in: .whitespacesAndNewlines)
        return [source, title, artist, album].joined(separator: "\u{1f}")
    }

    public static func shouldAnnouncePlaybackChange(from previous: PlaybackState, to current: PlaybackState) -> Bool {
        guard previous != current else { return false }

        switch (previous, current) {
        case (.playing, .paused), (.paused, .playing):
            return true
        case (.stopped, .playing), (.playing, .stopped):
            return true
        default:
            return false
        }
    }
}
