import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("Lyrics match")
struct LyricsMatchTests {
    private let query = LyricsQuery(title: "晴天", artist: "周杰伦", duration: 269)

    @Test("a cover by another artist is skipped")
    func skipsCoverByAnotherArtist() {
        let list = [
            LyricsCandidate(id: "1", title: "晴天 (原唱 周杰伦)", artists: ["RyaVocal"], duration: 270.7),
            LyricsCandidate(id: "2", title: "晴天", artists: ["周杰伦"], duration: 269.4),
        ]
        #expect(LyricsMatch.bestIndex(in: list, for: query) == 1)
    }

    @Test("a length outside the tolerance is rejected")
    func rejectsDurationOutsideTolerance() {
        let list = [LyricsCandidate(id: "1", title: "晴天", artists: ["周杰伦"], duration: 300)]
        #expect(LyricsMatch.bestIndex(in: list, for: query) == nil)
    }

    @Test("an unknown length skips the length check")
    func unknownDurationSkipsTheDurationCheck() {
        let unknown = LyricsQuery(title: "晴天", artist: "周杰伦", duration: 0)
        let list = [LyricsCandidate(id: "1", title: "晴天", artists: ["周杰伦"], duration: 300)]
        #expect(LyricsMatch.bestIndex(in: list, for: unknown) == 0)
    }

    @Test("one of several artists is enough")
    func matchesOneOfSeveralArtists() {
        let duet = LyricsQuery(title: "Señorita", artist: "Shawn Mendes, Camila Cabello", duration: 191)
        let list = [LyricsCandidate(id: "1", title: "Señorita", artists: ["Camila Cabello", "Shawn Mendes"], duration: 190.8)]
        #expect(LyricsMatch.bestIndex(in: list, for: duet) == 0)
    }
}
