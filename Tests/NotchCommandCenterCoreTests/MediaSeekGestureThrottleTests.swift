import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("Media seek gesture throttle")
struct MediaSeekGestureThrottleTests {
    @Test("accepts first gesture then throttles until interval elapses")
    func acceptsFirstGestureThenThrottlesUntilIntervalElapses() {
        let start = Date(timeIntervalSince1970: 1_000)
        var throttle = MediaSeekGestureThrottle(minimumInterval: 0.2)
        let first = throttle.shouldAccept(at: start)
        let tooSoon = throttle.shouldAccept(at: start.addingTimeInterval(0.19))
        let afterInterval = throttle.shouldAccept(at: start.addingTimeInterval(0.2))

        #expect(first)
        #expect(tooSoon == false)
        #expect(afterInterval)
    }

    @Test("reset allows the next gesture immediately")
    func resetAllowsTheNextGestureImmediately() {
        let start = Date(timeIntervalSince1970: 1_000)
        var throttle = MediaSeekGestureThrottle(minimumInterval: 0.2)

        let first = throttle.shouldAccept(at: start)
        throttle.reset()
        let afterReset = throttle.shouldAccept(at: start.addingTimeInterval(0.01))

        #expect(first)
        #expect(afterReset)
    }
}
