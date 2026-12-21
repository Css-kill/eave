import Testing
@testable import NotchCommandCenterCore

@Suite("Media source selection")
struct MediaSourceSelectionTests {
    private func track(_ name: String, _ bundle: String?, _ state: PlaybackState = .playing, title: String = "Song") -> MediaTrack {
        MediaTrack(title: title, artist: "", album: "", duration: 100, position: 0, playbackState: state, sourceName: name, sourceBundleIdentifier: bundle)
    }

    @Test("keys by bundle identifier, else by name")
    func keys() {
        #expect(MediaSourceSelection.key(of: track("Music", "com.apple.Music")) == "com.apple.Music")
        #expect(MediaSourceSelection.key(of: track("System", nil)) == "System")
        #expect(MediaSourceSelection.key(of: track("System", "")) == "System")
    }

    @Test("merges one track per app, first wins, skips unavailable, stable order")
    func merges() {
        let netease = track("网易云音乐", "com.netease.163music", title: "总有一天")
        let neteaseSound = MediaTrack.audioOutput(appName: "网易云音乐", bundleIdentifier: "com.netease.163music")
        let douyin = MediaTrack.audioOutput(appName: "抖音", bundleIdentifier: "com.douyin")
        let spotify = track("Spotify", "com.spotify.client", .unavailable)
        let merged = MediaSourceSelection.merged([netease, douyin, neteaseSound, spotify])
        #expect(merged.count == 2)
        #expect(merged.first { $0.sourceName == "网易云音乐" }?.title == "总有一天")
        #expect(MediaSourceSelection.merged([douyin, netease]).map(\.sourceName)
            == MediaSourceSelection.merged([netease, douyin]).map(\.sourceName))
    }

    @Test("keeps the pinned app while it is listed, else falls back")
    func choosesPinned() {
        let music = track("Music", "com.apple.Music", .paused)
        let douyin = MediaTrack.audioOutput(appName: "抖音", bundleIdentifier: "com.douyin")
        let sources = [music, douyin]
        #expect(MediaSourceSelection.choose(from: sources, pinned: "com.apple.Music", automatic: douyin) == music)
        #expect(MediaSourceSelection.choose(from: sources, pinned: "com.gone", automatic: douyin) == douyin)
        #expect(MediaSourceSelection.choose(from: sources, pinned: nil, automatic: douyin) == douyin)
    }

    @Test("steps between apps and wraps around")
    func steps() {
        let sources = [track("A", "a"), track("B", "b"), track("C", "c")]
        #expect(MediaSourceSelection.step(from: "a", in: sources, by: 1) == "b")
        #expect(MediaSourceSelection.step(from: "c", in: sources, by: 1) == "a")
        #expect(MediaSourceSelection.step(from: "a", in: sources, by: -1) == "c")
        #expect(MediaSourceSelection.step(from: "x", in: sources, by: 1) == "a")
        #expect(MediaSourceSelection.step(from: "a", in: [track("A", "a")], by: 1) == nil)
    }

    private let neteaseSound = MediaTrack.audioOutput(appName: "网易云音乐", bundleIdentifier: "com.netease.163music")
    private let douyinSound = MediaTrack.audioOutput(appName: "抖音", bundleIdentifier: "com.douyin")

    private func resolve(
        system: MediaTrack = .unavailable,
        players: [MediaTrack] = [],
        untitledPlaying: Set<String> = [],
        scripted: [MediaTrack] = [],
        audible: [MediaTrack] = [],
        pinned: String? = nil
    ) -> (track: MediaTrack, sources: [MediaTrack]) {
        MediaSourceSelection.resolve(
            system: system, players: players, untitledPlaying: untitledPlaying, scripted: scripted,
            history: nil, audible: audible, preferredAudible: audible.first, pinned: pinned
        )
    }

    private func readOnly(_ track: MediaTrack) -> MediaTrack {
        var track = track
        track.isControllable = false
        return track
    }

    @Test("only the app holding Now Playing, or one with its own commands, can be controlled")
    func controllableSources() {
        let netease = track("网易云音乐", "com.netease.163music", title: "Song")
        let video = track("Google Chrome", "com.google.Chrome", title: "Video")
        let music = track("Music", "com.apple.Music", title: "Tune")
        let sources = resolve(system: video, players: [netease, video, music], scripted: [music], audible: [douyinSound]).sources
        let controllable = Set(sources.filter(\.isControllable).map(\.sourceName))
        #expect(controllable == ["Google Chrome", "Music"])
        #expect(resolve(system: netease, players: [netease]).track.isControllable)
    }

    @Test("a song keeps its details while an app without a title holds Now Playing")
    func detailsSurviveAnUntitledPlayer() {
        let netease = track("网易云音乐", "com.netease.163music", title: "总有一天")
        let result = resolve(players: [netease], untitledPlaying: ["com.douyin"], audible: [douyinSound, neteaseSound])
        #expect(result.track == readOnly(netease))
        #expect(result.sources.count == 2)
        #expect(result.sources.contains(readOnly(netease)))
        #expect(result.sources.contains(douyinSound))
        #expect(resolve(players: [netease], audible: [douyinSound, neteaseSound], pinned: "com.netease.163music").track == readOnly(netease))
    }

    @Test("a song keeps its details while another app's titled media holds Now Playing")
    func detailsSurviveATitledPlayer() {
        let netease = track("网易云音乐", "com.netease.163music", title: "总有一天")
        let video = track("Google Chrome", "com.google.Chrome", title: "Video")
        let result = resolve(system: video, players: [netease, video], audible: [neteaseSound], pinned: "com.netease.163music")
        #expect(result.track == readOnly(netease))
        #expect(result.sources.count == 2)
        #expect(resolve(system: video, players: [netease, video]).track == video)
    }

    @Test("a paused song gives way to an app that is playing, but not to a passing sound")
    func pausedSong() {
        let paused = track("网易云音乐", "com.netease.163music", .paused)
        let chime = MediaTrack.audioOutput(appName: "WeChat", bundleIdentifier: "com.wechat")
        #expect(resolve(players: [paused], untitledPlaying: ["com.douyin"], audible: [chime, douyinSound]).track == douyinSound)
        #expect(resolve(players: [paused], audible: [chime]).track == readOnly(paused))
        #expect(resolve(audible: [chime]).track == chime)
    }

    @Test("a stopped scripted player is no source to switch to")
    func stoppedPlayer() {
        let stopped = track("Music", "com.apple.Music", .stopped)
        #expect(resolve(scripted: [stopped], audible: [douyinSound]).sources == [douyinSound])
    }
}
