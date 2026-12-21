import Foundation
import Testing
@testable import NotchCommandCenter
import NotchCommandCenterCore

@MainActor
@Suite("App model lyrics")
struct AppModelLyricsTests {
    private func track(_ title: String, position: TimeInterval = 0) -> MediaTrack {
        MediaTrack(
            title: title,
            artist: "Artist",
            album: "",
            duration: 200,
            position: position,
            playbackState: .playing,
            sourceName: "Music",
            sourceBundleIdentifier: "com.netease.163music"
        )
    }

    private let lyrics = Lyrics(lines: [
        LyricLine(time: 1, text: "one"),
        LyricLine(time: 2, text: "two"),
        LyricLine(time: 3, text: "three"),
    ])

    @Test("a new song asks for lyrics once, not on every position update")
    func newSongRequestsLyricsOnce() {
        let model = AppModel.preview(settings: .default)
        var requested: [LyricsQuery] = []
        model.lyricsRequested = { query, _ in requested.append(query) }

        model.updateMedia(track("A", position: 1))
        model.updateMedia(track("A", position: 2))

        #expect(requested.map(\.title) == ["A"])
    }

    @Test("lyrics that arrive after the song changed are dropped")
    func staleLyricsAreDropped() throws {
        let model = AppModel.preview(settings: .default)
        model.updateMedia(track("A"))
        let oldKey = try #require(model.media.lyricsKey)
        model.updateMedia(track("B"))

        model.media.applyLyrics(lyrics, forKey: oldKey)

        #expect(model.media.lyrics == nil)
    }

    @Test("turning lyrics off clears them and stops lookups")
    func turningLyricsOffClearsAndCancels() throws {
        let model = AppModel.preview(settings: .default)
        var requested = 0
        var cancelled = 0
        model.lyricsRequested = { _, _ in requested += 1 }
        model.lyricsCancelled = { cancelled += 1 }
        model.updateMedia(track("A"))
        model.media.applyLyrics(lyrics, forKey: try #require(model.media.lyricsKey))

        model.updateSettings { $0.lyricsEnabled = false }
        model.updateMedia(track("B"))

        #expect(model.media.lyrics == nil)
        #expect(cancelled == 1)
        #expect(requested == 1)
    }
}
