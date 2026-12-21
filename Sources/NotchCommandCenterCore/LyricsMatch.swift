import Foundation

/// One song in a lyrics service's search results.
public struct LyricsCandidate: Equatable, Sendable {
    public var id: String
    public var title: String
    public var artists: [String]
    public var duration: TimeInterval

    public init(id: String, title: String, artists: [String], duration: TimeInterval) {
        self.id = id
        self.title = title
        self.artists = artists
        self.duration = duration
    }
}

public enum LyricsMatch {
    public static let durationTolerance: TimeInterval = 3

    /// The first result that is the same song by the same artist. Search
    /// results often lead with covers and same-named songs, so the title
    /// alone is never enough.
    public static func bestIndex(in candidates: [LyricsCandidate], for query: LyricsQuery) -> Int? {
        let title = LyricsText.normalized(query.title)
        let artist = LyricsText.normalized(query.artist)
        guard !title.isEmpty else { return nil }

        return candidates.firstIndex { candidate in
            guard LyricsText.normalized(candidate.title) == title else { return false }

            let durationKnown = query.duration > 0 && candidate.duration > 0
            if durationKnown, abs(candidate.duration - query.duration) > durationTolerance {
                return false
            }

            // With no artist to compare, only a matching length vouches for it.
            guard !artist.isEmpty else { return durationKnown }
            return candidate.artists.contains { name in
                let other = LyricsText.normalized(name)
                return !other.isEmpty && (artist.contains(other) || other.contains(artist))
            }
        }
    }
}
