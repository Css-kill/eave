import Foundation

/// What is sent to a lyrics service: the song's name, its artist and its
/// length, nothing else.
public struct LyricsQuery: Hashable, Sendable, Codable {
    public var title: String
    public var artist: String
    public var duration: TimeInterval

    public init(title: String, artist: String, duration: TimeInterval) {
        self.title = title
        self.artist = artist
        self.duration = duration
    }

    /// One song: a version tag in brackets does not make a new key, a
    /// different length does.
    public var cacheKey: String {
        "\(LyricsText.normalized(title))|\(LyricsText.normalized(artist))|\(Int(duration.rounded()))"
    }
}

public enum LyricsText {
    private static let bracketed = try! NSRegularExpression(pattern: #"\([^)]*\)|\[[^\]]*\]|（[^）]*）|【[^】]*】"#)

    /// Lowercased, bracketed parts dropped, spaces and punctuation removed.
    public static func normalized(_ text: String) -> String {
        let range = NSRange(text.startIndex..., in: text)
        let stripped = bracketed.stringByReplacingMatches(in: text, range: range, withTemplate: "")
        return String(stripped.lowercased().unicodeScalars.filter {
            CharacterSet.alphanumerics.contains($0)
        }.map(Character.init))
    }
}

public enum LyricsQueryCleaner {
    static let browserBundleIdentifiers: Set<String> = [
        "com.apple.Safari",
        "com.google.Chrome",
        "com.microsoft.edgemac",
    ]

    /// Podcasts and video players: titles here are episodes and file names,
    /// never songs, so they are not sent anywhere.
    static let nonMusicBundleIdentifiers: Set<String> = [
        "com.apple.podcasts",
        "com.apple.TV",
        "com.apple.QuickTimePlayerX",
        "com.colliderli.iina",
        "org.videolan.vlc",
    ]

    /// Longer than any song: a mix, a talk or a film.
    static let maximumSongDuration: TimeInterval = 15 * 60

    private static let siteSuffixes = [" - YouTube", "_哔哩哔哩_bilibili", " - bilibili"]

    private static let videoTag = try! NSRegularExpression(
        pattern: #"\s*[\(\[（][^\)\]）]*(official|video|audio|mv|lyric|hd|4k)[^\)\]）]*[\)\]）]|\s*【[^】]*】"#,
        options: [.caseInsensitive]
    )

    public static func query(for track: MediaTrack) -> LyricsQuery? {
        guard track.playbackState != .unavailable, !track.isAudioOnly else { return nil }
        if let bundle = track.sourceBundleIdentifier, nonMusicBundleIdentifiers.contains(bundle) {
            return nil
        }
        guard track.duration <= maximumSongDuration else { return nil }

        var title = track.title.trimmingCharacters(in: .whitespacesAndNewlines)
        var artist = track.artist.trimmingCharacters(in: .whitespacesAndNewlines)

        if let bundle = track.sourceBundleIdentifier, browserBundleIdentifiers.contains(bundle) {
            for suffix in siteSuffixes where title.hasSuffix(suffix) {
                title.removeLast(suffix.count)
            }
            let range = NSRange(title.startIndex..., in: title)
            title = videoTag.stringByReplacingMatches(in: title, range: range, withTemplate: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            // Video sites report the channel as the artist; the
            // "Artist - Song" title is the better source of both.
            if let dash = title.range(of: " - ") {
                artist = title[..<dash.lowerBound].trimmingCharacters(in: .whitespaces)
                title = title[dash.upperBound...].trimmingCharacters(in: .whitespaces)
            }
            // A page title that cannot be split is too loose to match well.
            guard !artist.isEmpty else { return nil }
        }

        guard !title.isEmpty else { return nil }
        // A bare title with no length cannot be told apart from a cover.
        guard !artist.isEmpty || track.duration > 0 else { return nil }
        return LyricsQuery(title: title, artist: artist, duration: track.duration)
    }
}

public enum LyricsSourceID: String, CaseIterable, Sendable, Codable {
    case netease
    case qqMusic
    case lrclib
}

public enum LyricsSourceOrder {
    static let defaultOrder: [LyricsSourceID] = [.netease, .qqMusic, .lrclib]

    /// The playing app's own catalog first, since it has that exact song.
    public static func order(forBundleIdentifier bundleIdentifier: String?) -> [LyricsSourceID] {
        let first: LyricsSourceID?
        switch bundleIdentifier {
        case "com.tencent.QQMusicMac":
            first = .qqMusic
        case "com.netease.163music":
            first = .netease
        default:
            first = nil
        }
        guard let first else { return defaultOrder }
        return [first] + defaultOrder.filter { $0 != first }
    }
}
