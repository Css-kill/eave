import Foundation

/// Several apps can be playing at once. These rules list them, keep the one
/// the user picked on screen, and step between them.
public enum MediaSourceSelection {
    /// Identifies the app behind a track: its bundle identifier, else its name.
    public static func key(of track: MediaTrack) -> String {
        if let bundleIdentifier = track.sourceBundleIdentifier, !bundleIdentifier.isEmpty {
            return bundleIdentifier
        }
        return track.sourceName
    }

    /// The apps worth switching between: one track per app, the first
    /// candidate for an app winning (callers list richer sources first), in a
    /// stable order so the switcher does not reshuffle as states change.
    public static func merged(_ candidates: [MediaTrack]) -> [MediaTrack] {
        var seen = Set<String>()
        var result: [MediaTrack] = []
        for track in candidates where track.playbackState != .unavailable {
            if seen.insert(key(of: track)).inserted {
                result.append(track)
            }
        }
        return result.sorted {
            let order = $0.sourceName.localizedStandardCompare($1.sourceName)
            return order == .orderedSame ? key(of: $0) < key(of: $1) : order == .orderedAscending
        }
    }

    /// The pinned app while it is still among the sources; otherwise the
    /// automatic choice.
    public static func choose(from sources: [MediaTrack], pinned: String?, automatic: MediaTrack) -> MediaTrack {
        if let pinned, let track = sources.first(where: { key(of: $0) == pinned }) {
            return track
        }
        return automatic
    }

    /// What to show, and every app that could be shown instead.
    ///
    /// macOS names one app as Now Playing (`system`), and that app may give no
    /// title at all. `players` are all the apps that published a song, so a
    /// song keeps its details while another app holds Now Playing;
    /// `untitledPlaying` are those that say they play without saying what.
    /// Commands only reach the app holding Now Playing and those in
    /// `scripted`, which have commands of their own.
    public static func resolve(
        system: MediaTrack,
        players: [MediaTrack],
        untitledPlaying: Set<String>,
        scripted: [MediaTrack],
        history: MediaTrack?,
        audible: [MediaTrack],
        preferredAudible: MediaTrack?,
        pinned: String?
    ) -> (track: MediaTrack, sources: [MediaTrack]) {
        let players = players.map(readOnly)
        // NetEase's history stands in for a song nobody published, so nothing
        // says that another app would get its commands.
        let history = history.map { untitledPlaying.isEmpty && system.playbackState == .unavailable ? $0 : readOnly($0) }
        // Richer sources first: the first one for an app wins.
        let sources = merged(
            [system]
                + scripted.filter { $0.playbackState == .playing || $0.playbackState == .paused }
                + players + [history].compactMap { $0 } + audible
        )
        let automatic: MediaTrack
        let published = MediaProviderSelection.chooseAutomatic(candidates: scripted + players + [history].compactMap { $0 })
        if system.playbackState != .unavailable {
            automatic = system
        } else if published.playbackState == .playing {
            automatic = published
        } else if let playing = audible.first(where: { untitledPlaying.contains(key(of: $0)) }) {
            automatic = playing
        } else if published.playbackState != .unavailable {
            automatic = published
        } else {
            // Nothing says what it plays; show whichever app is making sound
            // so the page does not claim nothing is playing.
            automatic = preferredAudible ?? published
        }
        return (choose(from: sources, pinned: pinned, automatic: automatic), sources)
    }

    private static func readOnly(_ track: MediaTrack) -> MediaTrack {
        var track = track
        track.isControllable = false
        return track
    }

    /// The app `offset` places away from `current`, wrapping around. Nil when
    /// there is nothing to switch to.
    public static func step(from current: String?, in sources: [MediaTrack], by offset: Int) -> String? {
        guard sources.count > 1 else { return nil }
        let keys = sources.map(key(of:))
        guard let current, let index = keys.firstIndex(of: current) else {
            return keys[offset >= 0 ? 0 : keys.count - 1]
        }
        let count = keys.count
        return keys[((index + offset) % count + count) % count]
    }
}

extension MediaTrack {
    /// The app behind this track, as `MediaSourceSelection` keys it.
    public var sourceKey: String { MediaSourceSelection.key(of: self) }
}
