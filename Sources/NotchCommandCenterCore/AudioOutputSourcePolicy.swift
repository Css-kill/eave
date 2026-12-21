import Foundation

/// Decides which processes playing sound count as a media source when no
/// app has published Now Playing information.
public enum AudioOutputSourcePolicy {
    /// The outermost `.app` bundle an executable lives in, so a browser's or
    /// Electron app's audio helper maps back to the app the user knows.
    public static func outermostAppBundlePath(executablePath: String) -> String? {
        let components = executablePath.split(separator: "/", omittingEmptySubsequences: false)
        guard let index = components.firstIndex(where: { $0.hasSuffix(".app") }) else { return nil }
        let path = components[...index].joined(separator: "/")
        return path.isEmpty ? nil : path
    }

    /// Apple's own media apps publish Now Playing themselves; any other Apple
    /// process making sound is the system (alerts, Siri, calls), not media.
    public static func isEligible(bundleIdentifier: String?, ownBundleIdentifier: String?) -> Bool {
        guard let bundleIdentifier, !bundleIdentifier.isEmpty else { return false }
        if let ownBundleIdentifier, bundleIdentifier == ownBundleIdentifier { return false }
        return !bundleIdentifier.hasPrefix("com.apple.")
    }

    /// Picks the source to show: the one already shown if it is still
    /// playing, so two apps making sound do not make the page flicker.
    public static func preferredSource<Source: Equatable>(among sources: [Source], current: Source?) -> Source? {
        if let current, sources.contains(current) {
            return current
        }
        return sources.first
    }

    /// A track that does not say which app published it ("System") borrows
    /// the app that is making sound, so the page can show its name and icon.
    /// `audible` is only evaluated when the source is unknown.
    public static func fillingUnknownSource(of track: MediaTrack, from audible: @autoclosure () -> MediaTrack?) -> MediaTrack {
        guard track.playbackState == .playing,
              track.sourceBundleIdentifier?.isEmpty ?? true,
              track.sourceName.isEmpty || track.sourceName.caseInsensitiveCompare("System") == .orderedSame,
              let audible = audible(),
              let bundleIdentifier = audible.sourceBundleIdentifier, !bundleIdentifier.isEmpty
        else { return track }
        var filled = track
        filled.sourceName = audible.sourceName
        filled.sourceBundleIdentifier = bundleIdentifier
        return filled
    }

    /// Names the app behind a Now Playing track that did not say, so the
    /// card can open it and controls can reach it. In order: the app this
    /// song was last seen with (Now Playing names its app only some of the
    /// time); a player whose own report has the same song; the one app
    /// making sound, if there is exactly one. Otherwise it stays unnamed.
    /// `knownPlayers` is only read when the remembered song does not match.
    public static func attributingUnknownSource(
        of track: MediaTrack,
        knownPlayers: @autoclosure () -> [MediaTrack],
        remembered: MediaTrack?,
        audible: [MediaTrack]
    ) -> MediaTrack {
        guard isUnattributed(track) else { return track }

        if let remembered, !isUnattributed(remembered), isSameSong(remembered, track) {
            return borrowing(remembered, into: track)
        }
        if let player = knownPlayers().first(where: { !isUnattributed($0) && isSameSong($0, track) }) {
            return borrowing(player, into: track)
        }
        if track.playbackState == .playing, audible.count == 1 {
            return fillingUnknownSource(of: track, from: audible.first)
        }
        return track
    }

    public static func isUnattributed(_ track: MediaTrack) -> Bool {
        guard track.sourceBundleIdentifier?.isEmpty ?? true else { return false }
        return track.sourceName.isEmpty || track.sourceName.caseInsensitiveCompare("System") == .orderedSame
    }

    private static func isSameSong(_ a: MediaTrack, _ b: MediaTrack) -> Bool {
        let title = a.title.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty, title == b.title.trimmingCharacters(in: .whitespaces) else { return false }
        let artistA = a.artist.trimmingCharacters(in: .whitespaces)
        let artistB = b.artist.trimmingCharacters(in: .whitespaces)
        return artistA.isEmpty || artistB.isEmpty || artistA == artistB
    }

    private static func borrowing(_ source: MediaTrack, into track: MediaTrack) -> MediaTrack {
        var named = track
        named.sourceName = source.sourceName
        named.sourceBundleIdentifier = source.sourceBundleIdentifier
        return named
    }
}
