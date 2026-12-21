import Testing
@testable import NotchCommandCenterCore

@Suite("Media provider selection")
struct MediaProviderSelectionTests {
    @Test("automatic prefers an actively playing provider")
    func automaticPrefersActivelyPlayingProvider() {
        let spotify = MediaTrack.sample(sourceName: "Spotify", playbackState: .paused)
        let music = MediaTrack.sample(sourceName: "Music", playbackState: .playing)

        let selected = MediaProviderSelection.choose(
            preference: .automatic,
            spotify: spotify,
            music: music
        )

        #expect(selected.sourceName == "Music")
    }

    @Test("explicit preference uses requested provider when available")
    func explicitPreferenceUsesRequestedProviderWhenAvailable() {
        let spotify = MediaTrack.sample(sourceName: "Spotify", playbackState: .playing)
        let music = MediaTrack.sample(sourceName: "Music", playbackState: .paused)

        let selected = MediaProviderSelection.choose(
            preference: .appleMusic,
            spotify: spotify,
            music: music
        )

        #expect(selected.sourceName == "Music")
    }

    @Test("explicit preference falls back when requested provider is unavailable")
    func explicitPreferenceFallsBackWhenRequestedProviderIsUnavailable() {
        let spotify = MediaTrack.sample(sourceName: "Spotify", playbackState: .playing)
        let music = MediaTrack.unavailable

        let selected = MediaProviderSelection.choose(
            preference: .appleMusic,
            spotify: spotify,
            music: music
        )

        #expect(selected.sourceName == "Spotify")
    }

    @Test("automatic candidates prefer playing track over earlier paused fallback")
    func automaticCandidatesPreferPlayingTrackOverEarlierPausedFallback() {
        let music = MediaTrack.sample(sourceName: "Music", playbackState: .paused)
        let netease = MediaTrack.sample(sourceName: "网易云音乐", playbackState: .playing)

        let selected = MediaProviderSelection.chooseAutomatic(candidates: [music, netease])

        #expect(selected.sourceName == "网易云音乐")
    }

    @Test("automatic candidates keep first paused track when nothing is playing")
    func automaticCandidatesKeepFirstPausedTrackWhenNothingIsPlaying() {
        let system = MediaTrack.unavailable
        let music = MediaTrack.sample(sourceName: "Music", playbackState: .paused)
        let spotify = MediaTrack.sample(sourceName: "Spotify", playbackState: .paused)

        let selected = MediaProviderSelection.chooseAutomatic(candidates: [system, music, spotify])

        #expect(selected.sourceName == "Music")
    }
}

private extension MediaTrack {
    static func sample(sourceName: String, playbackState: PlaybackState) -> MediaTrack {
        MediaTrack(
            title: "Song",
            artist: "Artist",
            album: "Album",
            duration: 120,
            position: 30,
            playbackState: playbackState,
            sourceName: sourceName
        )
    }
}
