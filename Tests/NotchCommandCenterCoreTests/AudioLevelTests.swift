import Testing
@testable import NotchCommandCenterCore

@Suite("Audio level")
struct AudioLevelTests {
    @Test("clamps samples to visible waveform range")
    func clampsSamplesToVisibleWaveformRange() {
        let snapshot = AudioLevelSnapshot(inputLevel: 1.4, outputLevel: -0.5, samples: [-1.2, -0.25, 0.8, 2.0])

        #expect(snapshot.inputLevel == 1)
        #expect(snapshot.outputLevel == 0)
        #expect(snapshot.samples == [-1, -0.25, 0.8, 1])
    }

    @Test("system volume snapshot clamps level and hides muted output")
    func systemVolumeSnapshotClampsLevelAndHidesMutedOutput() {
        let loud = SystemVolumeSnapshot(level: 1.4, muted: false)
        let muted = SystemVolumeSnapshot(level: 0.62, muted: true)
        let unavailable = SystemVolumeSnapshot.unavailable

        #expect(loud.level == 1)
        #expect(loud.displayedLevel == 1)
        #expect(muted.level == 0.62)
        #expect(muted.displayedLevel == 0)
        #expect(unavailable.isAvailable == false)
        #expect(unavailable.displayedLevel == 0)
    }

    @Test("volume planner maps drag location to clamped level")
    func volumePlannerMapsDragLocationToClampedLevel() {
        #expect(VolumeLevelPlanner.level(locationX: 24, width: 120) == 0.2)
        #expect(VolumeLevelPlanner.level(locationX: -12, width: 120) == 0)
        #expect(VolumeLevelPlanner.level(locationX: 180, width: 120) == 1)
        #expect(VolumeLevelPlanner.level(locationX: 40, width: 0) == 0)
    }
}
