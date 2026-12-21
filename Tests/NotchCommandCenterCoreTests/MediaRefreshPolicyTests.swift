import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("Media refresh policy")
struct MediaRefreshPolicyTests {
    @Test("disabled media never refreshes")
    func disabledMediaNeverRefreshes() {
        #expect(!MediaRefreshPolicy.shouldRefresh(
            tick: 1,
            mediaEnabled: false,
            isVisible: true,
            isExpanded: true,
            selectedModule: .media,
            playbackState: .playing
        ))
    }

    @Test("visible media module refreshes every tick")
    func visibleMediaModuleRefreshesEveryTick() {
        #expect(MediaRefreshPolicy.shouldRefresh(
            tick: 2,
            mediaEnabled: true,
            isVisible: true,
            isExpanded: true,
            selectedModule: .media,
            playbackState: .unavailable
        ))
    }

    @Test("active media refreshes every tick even outside the media module")
    func activeMediaRefreshesEveryTick() {
        #expect(MediaRefreshPolicy.shouldRefresh(
            tick: 3,
            mediaEnabled: true,
            isVisible: true,
            isExpanded: false,
            selectedModule: .stats,
            playbackState: .playing
        ))
    }

    @Test("idle closed media refreshes only on the background interval")
    func idleClosedMediaRefreshesOnlyOnBackgroundInterval() {
        #expect(!MediaRefreshPolicy.shouldRefresh(
            tick: 2,
            mediaEnabled: true,
            isVisible: true,
            isExpanded: false,
            selectedModule: .stats,
            playbackState: .unavailable
        ))
        #expect(MediaRefreshPolicy.shouldRefresh(
            tick: MediaRefreshPolicy.idleInterval,
            mediaEnabled: true,
            isVisible: true,
            isExpanded: false,
            selectedModule: .stats,
            playbackState: .unavailable
        ))
    }

    @Test("hidden idle media refreshes only on the hidden interval")
    func hiddenIdleMediaRefreshesOnlyOnHiddenInterval() {
        #expect(!MediaRefreshPolicy.shouldRefresh(
            tick: MediaRefreshPolicy.idleInterval,
            mediaEnabled: true,
            isVisible: false,
            isExpanded: false,
            selectedModule: .stats,
            playbackState: .unavailable
        ))
        #expect(MediaRefreshPolicy.shouldRefresh(
            tick: MediaRefreshPolicy.hiddenInterval,
            mediaEnabled: true,
            isVisible: false,
            isExpanded: false,
            selectedModule: .stats,
            playbackState: .unavailable
        ))
    }

    @Test("helper fallback cache backs off unavailable sessions longer than active sessions")
    func helperFallbackCacheBacksOffUnavailableSessionsLongerThanActiveSessions() {
        #expect(MediaHelperFallbackPolicy.cacheInterval(for: .unavailable) == 15)
        #expect(MediaHelperFallbackPolicy.cacheInterval(for: .stopped) == 15)
        #expect(MediaHelperFallbackPolicy.cacheInterval(for: .playing) == 5)
        #expect(MediaHelperFallbackPolicy.cacheInterval(for: .paused) == 5)
    }

    @Test("helper fallback re-checks quickly while the media page is on screen")
    func helperFallbackRechecksQuicklyWhileTheMediaPageIsOnScreen() {
        #expect(MediaHelperFallbackPolicy.cacheInterval(for: .unavailable, isWatched: true) == 2)
        #expect(MediaHelperFallbackPolicy.cacheInterval(for: .playing, isWatched: true) == 5)
    }

    @Test("a cached playing track keeps moving instead of freezing until the cache expires")
    func cachedPlayingTrackKeepsMoving() {
        let cachedAt = Date(timeIntervalSince1970: 1_000)
        let track = MediaTrack(title: "Song", artist: "A", album: "", duration: 240, position: 221.77, playbackState: .playing, sourceName: "App")

        let projected = MediaHelperFallbackPolicy.projected(track, cachedAt: cachedAt, now: cachedAt.addingTimeInterval(3))

        #expect(abs(projected.position - 224.77) < 0.0001)
        #expect(projected.title == "Song")
    }

    @Test("a cached track never runs past its end")
    func cachedTrackStopsAtItsEnd() {
        let cachedAt = Date(timeIntervalSince1970: 1_000)
        let track = MediaTrack(title: "Song", artist: "A", album: "", duration: 240, position: 238, playbackState: .playing, sourceName: "App")

        let projected = MediaHelperFallbackPolicy.projected(track, cachedAt: cachedAt, now: cachedAt.addingTimeInterval(4))

        #expect(projected.position == 240)
    }

    @Test("a cached paused track stays where it was")
    func cachedPausedTrackStaysPut() {
        let cachedAt = Date(timeIntervalSince1970: 1_000)
        let track = MediaTrack(title: "Song", artist: "A", album: "", duration: 240, position: 100, playbackState: .paused, sourceName: "App")

        let projected = MediaHelperFallbackPolicy.projected(track, cachedAt: cachedAt, now: cachedAt.addingTimeInterval(4))

        #expect(projected.position == 100)
    }
}
