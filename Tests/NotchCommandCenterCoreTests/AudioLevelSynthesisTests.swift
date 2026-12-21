import Testing
@testable import NotchCommandCenterCore

@Suite("Audio level synthesis")
struct AudioLevelSynthesisTests {
    @Test("rhythmic synthesis is active while media is playing")
    func rhythmicSynthesisIsActiveWhileMediaIsPlaying() {
        let track = MediaTrack(
            title: "Track",
            artist: "Artist",
            album: "Album",
            duration: 180,
            position: 24,
            playbackState: .playing,
            sourceName: "Music"
        )

        let snapshot = AudioLevelSynthesizer.snapshot(for: track)

        #expect(snapshot.outputLevel > 0)
        #expect(snapshot.samples.prefix(4).contains { abs($0) > 0.05 })
    }

    @Test("rhythmic synthesis is silent while media is paused")
    func rhythmicSynthesisIsSilentWhileMediaIsPaused() {
        let track = MediaTrack(
            title: "Track",
            artist: "Artist",
            album: "Album",
            duration: 180,
            position: 24,
            playbackState: .paused,
            sourceName: "Music"
        )

        let snapshot = AudioLevelSynthesizer.snapshot(for: track)

        #expect(snapshot.outputLevel == 0)
        #expect(snapshot.samples.allSatisfy { $0 == 0 })
    }
}
