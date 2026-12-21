import Testing
@testable import NotchCommandCenterCore

@Suite("Audio output source policy")
struct AudioOutputSourcePolicyTests {
    @Test("helpers map back to the outermost app")
    func helpersMapBackToTheOutermostApp() {
        #expect(AudioOutputSourcePolicy.outermostAppBundlePath(
            executablePath: "/Applications/抖音.app/Contents/Frameworks/抖音 Helper.app/Contents/MacOS/抖音 Helper"
        ) == "/Applications/抖音.app")
        #expect(AudioOutputSourcePolicy.outermostAppBundlePath(executablePath: "/usr/sbin/coreaudiod") == nil)
    }

    @Test("system and own processes are not media sources")
    func systemAndOwnProcessesAreNotMediaSources() {
        #expect(AudioOutputSourcePolicy.isEligible(bundleIdentifier: "com.ss.iphone.ugc.Aweme", ownBundleIdentifier: "me.notch"))
        #expect(!AudioOutputSourcePolicy.isEligible(bundleIdentifier: "com.apple.Siri", ownBundleIdentifier: "me.notch"))
        #expect(!AudioOutputSourcePolicy.isEligible(bundleIdentifier: "me.notch", ownBundleIdentifier: "me.notch"))
        #expect(!AudioOutputSourcePolicy.isEligible(bundleIdentifier: nil, ownBundleIdentifier: "me.notch"))
    }

    @Test("the source already shown wins while it keeps playing")
    func theSourceAlreadyShownWinsWhileItKeepsPlaying() {
        #expect(AudioOutputSourcePolicy.preferredSource(among: ["a", "b"], current: "b") == "b")
        #expect(AudioOutputSourcePolicy.preferredSource(among: ["a", "b"], current: "c") == "a")
        #expect(AudioOutputSourcePolicy.preferredSource(among: [String](), current: "c") == nil)
    }

    @Test("an unknown source borrows the app making sound")
    func unknownSourceBorrowsTheAudibleApp() {
        let audible = MediaTrack.audioOutput(appName: "Google Chrome", bundleIdentifier: "com.google.Chrome")
        var web = MediaTrack(title: "Video", artist: "", album: "", duration: 300, position: 10, playbackState: .playing, sourceName: "System", sourceBundleIdentifier: nil, artworkData: nil)

        let filled = AudioOutputSourcePolicy.fillingUnknownSource(of: web, from: audible)
        #expect(filled.sourceName == "Google Chrome")
        #expect(filled.sourceBundleIdentifier == "com.google.Chrome")
        #expect(filled.title == "Video")
        #expect(!filled.isAudioOnly)

        web.sourceName = "Spotify"
        web.sourceBundleIdentifier = "com.spotify.client"
        #expect(AudioOutputSourcePolicy.fillingUnknownSource(of: web, from: audible).sourceName == "Spotify")

        web.sourceName = "System"
        web.sourceBundleIdentifier = nil
        web.playbackState = .paused
        #expect(AudioOutputSourcePolicy.fillingUnknownSource(of: web, from: audible).sourceName == "System")
    }

    @Test("an unnamed track is matched to the player reporting the same song, even paused")
    func attributesBySong() {
        let unnamed = MediaTrack(title: "不浪漫罪名", artist: "王杰", album: "", duration: 280, position: 150, playbackState: .paused, sourceName: "System", sourceBundleIdentifier: nil)
        let netease = MediaTrack(title: "不浪漫罪名", artist: "王杰", album: "", duration: 280, position: 0, playbackState: .playing, sourceName: "网易云音乐", sourceBundleIdentifier: "com.netease.163music")
        let douyin = MediaTrack.audioOutput(appName: "抖音", bundleIdentifier: "com.douyin")
        let neteaseSound = MediaTrack.audioOutput(appName: "网易云音乐", bundleIdentifier: "com.netease.163music")

        let named = AudioOutputSourcePolicy.attributingUnknownSource(of: unnamed, knownPlayers: [netease], remembered: nil, audible: [douyin, neteaseSound])
        #expect(named.sourceBundleIdentifier == "com.netease.163music")
        #expect(named.playbackState == .paused)

        // Remembered from an earlier match once the player stops reporting it.
        #expect(AudioOutputSourcePolicy.attributingUnknownSource(of: unnamed, knownPlayers: [], remembered: named, audible: [douyin]).sourceName == "网易云音乐")

        // A remembered song is matched without reading the players at all.
        var readPlayers = false
        func players() -> [MediaTrack] { readPlayers = true; return [] }
        _ = AudioOutputSourcePolicy.attributingUnknownSource(of: unnamed, knownPlayers: players(), remembered: named, audible: [])
        #expect(!readPlayers)

        // Two apps making sound and nothing matching: no guess.
        var playing = unnamed
        playing.playbackState = .playing
        #expect(AudioOutputSourcePolicy.attributingUnknownSource(of: playing, knownPlayers: [], remembered: nil, audible: [douyin, neteaseSound]).sourceName == "System")
        // Exactly one app making sound: that one.
        #expect(AudioOutputSourcePolicy.attributingUnknownSource(of: playing, knownPlayers: [], remembered: nil, audible: [douyin]).sourceName == "抖音")
        // A different song is not matched.
        var other = netease
        other.title = "另一首"
        #expect(AudioOutputSourcePolicy.attributingUnknownSource(of: unnamed, knownPlayers: [other], remembered: nil, audible: []).sourceName == "System")
    }
}
