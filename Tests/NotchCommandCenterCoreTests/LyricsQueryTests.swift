import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("Lyrics query")
struct LyricsQueryTests {
    private func track(_ title: String, _ artist: String, bundle: String?, state: PlaybackState = .playing) -> MediaTrack {
        MediaTrack(
            title: title,
            artist: artist,
            album: "",
            duration: 240,
            position: 0,
            playbackState: state,
            sourceName: "App",
            sourceBundleIdentifier: bundle
        )
    }

    @Test("a music app's track is used as reported")
    func appTracksAreUsedAsReported() throws {
        let query = try #require(LyricsQueryCleaner.query(for: track(" 晴天 ", "周杰伦", bundle: "com.netease.163music")))
        #expect(query.title == "晴天")
        #expect(query.artist == "周杰伦")
        #expect(query.duration == 240)
    }

    @Test("a browser title is cleaned and split into artist and song")
    func browserTitlesAreCleanedAndSplit() throws {
        let query = try #require(LyricsQueryCleaner.query(for: track(
            "Ed Sheeran - Shape of You (Official Music Video) - YouTube",
            "",
            bundle: "com.google.Chrome"
        )))
        #expect(query.title == "Shape of You")
        #expect(query.artist == "Ed Sheeran")
    }

    @Test("a browser title with no artist is not looked up")
    func browserTitleWithoutArtistIsSkipped() {
        #expect(LyricsQueryCleaner.query(for: track("Lo-fi beats to study to - YouTube", "", bundle: "com.apple.Safari")) == nil)
    }

    @Test("nothing playing has no query")
    func nothingPlayingHasNoQuery() {
        #expect(LyricsQueryCleaner.query(for: .unavailable) == nil)
    }

    @Test("a bracketed version tag does not change the cache key at the same length")
    func versionsShareTheirCacheKeyOnlyWhenTheyMatch() throws {
        let live = try #require(LyricsQueryCleaner.query(for: track("晴天 (Live)", "周杰伦", bundle: nil)))
        let studio = try #require(LyricsQueryCleaner.query(for: track("晴天", "周杰伦", bundle: nil)))
        #expect(live.cacheKey == studio.cacheKey)
        let longer = LyricsQuery(title: "晴天", artist: "周杰伦", duration: 300)
        #expect(longer.cacheKey != studio.cacheKey)
    }

    @Test("the playing app's own catalog is asked first")
    func playingAppGoesFirst() {
        #expect(LyricsSourceOrder.order(forBundleIdentifier: "com.tencent.QQMusicMac") == [.qqMusic, .netease, .lrclib])
        #expect(LyricsSourceOrder.order(forBundleIdentifier: "com.netease.163music") == [.netease, .qqMusic, .lrclib])
        #expect(LyricsSourceOrder.order(forBundleIdentifier: "com.spotify.client") == [.netease, .qqMusic, .lrclib])
    }

    @Test("an app playing audio without track details is not looked up")
    func audioOnlyIsSkipped() {
        let audio = MediaTrack.audioOutput(appName: "抖音", bundleIdentifier: "com.example.app")
        #expect(LyricsQueryCleaner.query(for: audio) == nil)
    }

    @Test("a title with no artist and no length is not looked up")
    func bareTitleIsSkipped() {
        var bare = track("Song", "", bundle: "com.example.player")
        bare.duration = 0
        #expect(LyricsQueryCleaner.query(for: bare) == nil)
    }

    @Test("podcasts, video players and long recordings are not looked up")
    func nonMusicIsSkipped() {
        #expect(LyricsQueryCleaner.query(for: track("Episode 12", "Show", bundle: "com.apple.podcasts")) == nil)
        #expect(LyricsQueryCleaner.query(for: track("movie.mkv", "", bundle: "com.colliderli.iina")) == nil)
        var long = track("Mix", "DJ", bundle: "com.spotify.client")
        long.duration = 3600
        #expect(LyricsQueryCleaner.query(for: long) == nil)
    }

    @Test("a browser title is split even when the channel is reported as the artist")
    func browserTitleWithChannelArtistIsSplit() throws {
        let query = try #require(LyricsQueryCleaner.query(for: track(
            "Ed Sheeran - Shape of You (Official Music Video)",
            "EdSheeranVEVO",
            bundle: "com.google.Chrome"
        )))
        #expect(query.title == "Shape of You")
        #expect(query.artist == "Ed Sheeran")
    }
}
