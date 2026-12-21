import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("Media seek planner")
struct MediaSeekPlannerTests {
    @Test("drag progress maps to a clamped target position")
    func dragProgressMapsToClampedTargetPosition() {
        #expect(MediaSeekPlanner.targetPosition(progress: 0.25, duration: 200) == 50)
        #expect(MediaSeekPlanner.targetPosition(progress: -0.2, duration: 200) == 0)
        #expect(MediaSeekPlanner.targetPosition(progress: 1.4, duration: 200) == 200)
        #expect(MediaSeekPlanner.targetPosition(progress: 0.5, duration: 0) == 0)
    }

    @Test("gesture delta seeks relative to current position and clamps")
    func gestureDeltaSeeksRelativeToCurrentPositionAndClamps() {
        #expect(MediaSeekPlanner.targetPosition(current: 40, duration: 180, delta: 10) == 50)
        #expect(MediaSeekPlanner.targetPosition(current: 4, duration: 180, delta: -10) == 0)
        #expect(MediaSeekPlanner.targetPosition(current: 175, duration: 180, delta: 10) == 180)
        #expect(MediaSeekPlanner.targetPosition(current: 40, duration: 0, delta: 10) == 0)
    }
}
