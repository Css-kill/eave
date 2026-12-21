import Testing
@testable import NotchCommandCenterCore

@Suite("Audio bar motion")
struct AudioBarMotionTests {
    @Test("bars move over time and stay in range")
    func barsMoveOverTime() {
        let levels = Array(repeating: 0.6, count: 12)
        let now = AudioBarMotion.heights(levels: levels, count: 12, time: 100)
        let later = AudioBarMotion.heights(levels: levels, count: 12, time: 100.3)
        #expect(now != later)
        #expect((now + later).allSatisfy { $0 > 0 && $0 <= 1 })
    }

    @Test("moves even without level data, and louder levels reach higher")
    func louderReachesHigher() {
        let silent = AudioBarMotion.heights(levels: [], count: 8, time: 5)
        #expect(silent.count == 8)
        #expect(silent.allSatisfy { $0 > 0 })
        let quiet = AudioBarMotion.heights(levels: Array(repeating: 0.1, count: 8), count: 8, time: 5)
        let loud = AudioBarMotion.heights(levels: Array(repeating: 0.9, count: 8), count: 8, time: 5)
        #expect(zip(quiet, loud).allSatisfy { $0 <= $1 })
    }
}
