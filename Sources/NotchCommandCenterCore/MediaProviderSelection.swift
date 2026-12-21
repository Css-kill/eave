public enum MediaProviderPreference: String, CaseIterable, Codable, Identifiable, Sendable {
    case automatic
    case appleMusic
    case spotify

    public var id: String { rawValue }

    public var displayName: String {
        displayName(language: .current)
    }

    public func displayName(language: ProductLanguage) -> String {
        switch self {
        case .automatic:
            return ProductText.text(.mediaProviderAutomatic, language: language)
        case .appleMusic:
            return ProductText.text(.mediaProviderAppleMusic, language: language)
        case .spotify:
            return ProductText.text(.mediaProviderSpotify, language: language)
        }
    }
}

public enum MediaProviderSelection {
    public static func choose(
        preference: MediaProviderPreference,
        spotify: MediaTrack,
        music: MediaTrack
    ) -> MediaTrack {
        switch preference {
        case .automatic:
            return automatic(spotify: spotify, music: music)
        case .appleMusic:
            return preferred(music, fallback: spotify)
        case .spotify:
            return preferred(spotify, fallback: music)
        }
    }

    private static func automatic(spotify: MediaTrack, music: MediaTrack) -> MediaTrack {
        chooseAutomatic(candidates: [music, spotify])
    }

    public static func chooseAutomatic(candidates: [MediaTrack]) -> MediaTrack {
        if let playing = candidates.first(where: { $0.playbackState == .playing }) {
            return playing
        }
        if let available = candidates.first(where: { $0.playbackState != .unavailable }) {
            return available
        }
        return .unavailable
    }

    private static func preferred(_ track: MediaTrack, fallback: MediaTrack) -> MediaTrack {
        if track.playbackState != .unavailable {
            return track
        }
        if fallback.playbackState != .unavailable {
            return fallback
        }
        return .unavailable
    }
}
