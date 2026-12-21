import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("Media track")
struct MediaTrackTests {
    @Test("source bundle identifier is optional metadata")
    func sourceBundleIdentifierIsOptionalMetadata() {
        let track = MediaTrack(
            title: "Song",
            artist: "Artist",
            album: "Album",
            duration: 120,
            position: 30,
            playbackState: .playing,
            sourceName: "NetEase Cloud Music",
            sourceBundleIdentifier: "com.netease.163music"
        )

        #expect(track.sourceBundleIdentifier == "com.netease.163music")
    }

    @Test("legacy media track JSON decodes without source bundle identifier")
    func legacyMediaTrackJSONDecodesWithoutSourceBundleIdentifier() throws {
        let data = Data(
            """
            {
              "title": "Song",
              "artist": "Artist",
              "album": "Album",
              "duration": 120,
              "position": 30,
              "playbackState": "playing",
              "sourceName": "Music"
            }
            """.utf8
        )

        let track = try JSONDecoder().decode(MediaTrack.self, from: data)

        #expect(track.sourceBundleIdentifier == nil)
    }
}
