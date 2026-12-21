import Foundation
import Testing
@testable import NotchCommandCenter
import NotchCommandCenterCore

@Suite("System now playing track selection")
struct SystemNowPlayingTrackSelectionTests {
    @Test("direct MediaRemote track wins without consulting helper")
    func directMediaRemoteTrackWinsWithoutConsultingHelper() {
        let direct = MediaTrack(
            title: "Song",
            artist: "Artist",
            album: "Album",
            duration: 180,
            position: 42,
            playbackState: .playing,
            sourceName: "网易云音乐",
            sourceBundleIdentifier: "com.netease.163music",
            artworkData: Data([0xFF, 0xD8, 0xFF])
        )
        var helperCalls = 0

        let selected = SystemNowPlayingTrackSelection.preferredTrack(direct: direct) {
            helperCalls += 1
            return MediaTrack.unavailable
        }

        #expect(selected == direct)
        #expect(helperCalls == 0)
    }

    @Test("fresh streamed track wins over a slower direct snapshot")
    func freshStreamedTrackWinsOverSlowerDirectSnapshot() {
        let direct = MediaTrack(
            title: "旧状态",
            artist: "Artist",
            album: "Album",
            duration: 180,
            position: 42,
            playbackState: .playing,
            sourceName: "网易云音乐"
        )
        let streamed = MediaTrack(
            title: "新状态",
            artist: "Artist",
            album: "Album",
            duration: 180,
            position: 42,
            playbackState: .paused,
            sourceName: "网易云音乐"
        )
        var helperCalls = 0

        let selected = SystemNowPlayingTrackSelection.preferredTrack(
            direct: direct,
            streamed: streamed
        ) {
            helperCalls += 1
            return nil
        }

        #expect(selected == streamed)
        #expect(helperCalls == 0)
    }

    @Test("helper track is fallback when direct MediaRemote is unavailable")
    func helperTrackIsFallbackWhenDirectMediaRemoteIsUnavailable() {
        let helper = MediaTrack(
            title: "Fallback Song",
            artist: "",
            album: "",
            duration: 60,
            position: 3,
            playbackState: .paused,
            sourceName: "System"
        )

        let selected = SystemNowPlayingTrackSelection.preferredTrack(direct: .unavailable) {
            helper
        }

        #expect(selected == helper)
    }

    @Test("playing application with empty title becomes an app now playing track")
    func playingApplicationWithEmptyTitleBecomesAppNowPlayingTrack() {
        let track = SystemNowPlayingTrackFactory.track(
            title: "",
            artist: "",
            album: "",
            duration: 147.934,
            position: 0,
            playbackRate: 1,
            sourceName: nil,
            sourceBundleIdentifier: nil,
            artworkData: nil,
            application: NowPlayingApplicationSnapshot(
                displayName: "抖音",
                bundleIdentifier: "com.bytedance.douyin.desktop",
                isPlaying: true
            )
        )

        #expect(track.playbackState == .playing)
        #expect(track.title == "抖音")
        #expect(track.sourceName == "抖音")
        #expect(track.sourceBundleIdentifier == "com.bytedance.douyin.desktop")
    }

    @Test("paused application state wins over stale positive playback rate")
    func pausedApplicationStateWinsOverStalePositivePlaybackRate() {
        let track = SystemNowPlayingTrackFactory.track(
            title: "情人",
            artist: "Beyond",
            album: "乐与怒",
            duration: 300,
            position: 292,
            playbackRate: 1,
            sourceName: "网易云音乐",
            sourceBundleIdentifier: "com.netease.163music",
            artworkData: nil,
            application: NowPlayingApplicationSnapshot(
                displayName: "网易云音乐",
                bundleIdentifier: "com.netease.163music",
                isPlaying: false
            )
        )

        #expect(track.playbackState == .paused)
    }

    @Test("now playing application wins over media metadata source")
    func nowPlayingApplicationWinsOverMediaMetadataSource() {
        let track = SystemNowPlayingTrackFactory.track(
            title: "老实人 sask 英雄联盟直播",
            artist: "",
            album: "",
            duration: 787,
            position: 785,
            playbackRate: 1,
            sourceName: "抖音",
            sourceBundleIdentifier: "com.bytedance.douyin.desktop",
            artworkData: nil,
            application: NowPlayingApplicationSnapshot(
                displayName: "Google Chrome",
                bundleIdentifier: "com.google.Chrome",
                isPlaying: true
            )
        )

        #expect(track.title == "老实人 sask 英雄联盟直播")
        #expect(track.sourceName == "Google Chrome")
        #expect(track.sourceBundleIdentifier == "com.google.Chrome")
    }

    @Test("system application without bundle is not informative")
    func systemApplicationWithoutBundleIsNotInformative() {
        let system = NowPlayingApplicationSnapshot(
            displayName: "System",
            bundleIdentifier: nil,
            isPlaying: true
        )
        let chrome = NowPlayingApplicationSnapshot(
            displayName: "Google Chrome",
            bundleIdentifier: "com.google.Chrome",
            isPlaying: true
        )

        #expect(!system.isInformativeSource)
        #expect(chrome.isInformativeSource)
    }

    @Test("system application with private bundle is not informative")
    func systemApplicationWithPrivateBundleIsNotInformative() {
        let system = NowPlayingApplicationSnapshot(
            displayName: "System",
            bundleIdentifier: "com.apple.mediaremote.system",
            isPlaying: true
        )

        #expect(!system.isInformativeSource)
    }

    @Test("every player the adapter lists is read, and those without a title are told apart")
    func playerList() throws {
        let received = Date(timeIntervalSince1970: 1_000)
        let line = #"{"clients":[{"available":true,"title":"Song","artist":"Singer","album":"Album","duration":200,"position":10,"playing":true,"sourceName":"网易云音乐","sourceBundleIdentifier":"com.netease.163music"},{"available":true,"title":"","playing":true,"sourceName":"抖音","sourceBundleIdentifier":"com.douyin"},{"available":true,"title":"","playing":false,"sourceBundleIdentifier":"com.idle"}]}"#
        let list = try #require(MediaRemotePlayerList(line: line, receivedAt: received))
        #expect(list.untitledPlaying == ["com.douyin"])
        let track = try #require(list.tracks(at: received.addingTimeInterval(5)).first)
        #expect(list.tracks(at: received).count == 1)
        #expect(track.title == "Song")
        #expect(track.album == "Album")
        #expect(track.position == 15)
        #expect(track.sourceBundleIdentifier == "com.netease.163music")
        #expect(MediaRemotePlayerList(line: #"{"available":false}"#, receivedAt: received) == nil)
    }
}
