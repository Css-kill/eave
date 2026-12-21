import Testing
@testable import NotchCommandCenterCore

@Suite("Closed activity")
struct ClosedActivityTests {
    @Test("derives idle when no visible closed activity is running")
    func derivesIdleWhenNoVisibleClosedActivityIsRunning() {
        let activity = ClosedActivity.derive(
            mediaEnabled: true,
            track: .unavailable,
            timerEnabled: true,
            timerRunning: false,
            remaining: 0
        )

        #expect(activity == .idle)
    }

    @Test("derives media when a playable track is available")
    func derivesMediaWhenAPlayableTrackIsAvailable() {
        let track = MediaTrack.sample(playbackState: .paused)

        let activity = ClosedActivity.derive(
            mediaEnabled: true,
            track: track,
            timerEnabled: false,
            timerRunning: false,
            remaining: 0
        )

        #expect(activity == .media(track))
    }

    @Test("derives timer when only countdown is running")
    func derivesTimerWhenOnlyCountdownIsRunning() {
        let activity = ClosedActivity.derive(
            mediaEnabled: false,
            track: MediaTrack.sample(playbackState: .playing),
            timerEnabled: true,
            timerRunning: true,
            remaining: 90
        )

        #expect(activity == .timer(remaining: 90))
    }

    @Test("derives combined activity when media and timer are both active")
    func derivesCombinedActivityWhenMediaAndTimerAreBothActive() {
        let track = MediaTrack.sample(playbackState: .playing)

        let activity = ClosedActivity.derive(
            mediaEnabled: true,
            track: track,
            timerEnabled: true,
            timerRunning: true,
            remaining: 45
        )

        #expect(activity == .mediaWithTimer(track, remaining: 45))
    }

    @Test("ignores unavailable and stopped media tracks")
    func ignoresUnavailableAndStoppedMediaTracks() {
        for state in [PlaybackState.unavailable, .stopped] {
            let activity = ClosedActivity.derive(
                mediaEnabled: true,
                track: MediaTrack.sample(playbackState: state),
                timerEnabled: false,
                timerRunning: false,
                remaining: 0
            )

            #expect(activity == .idle)
        }
    }
}

private extension MediaTrack {
    static func sample(playbackState: PlaybackState) -> MediaTrack {
        MediaTrack(
            title: "Track",
            artist: "Artist",
            album: "Album",
            duration: 180,
            position: 30,
            playbackState: playbackState,
            sourceName: "Music"
        )
    }
}
