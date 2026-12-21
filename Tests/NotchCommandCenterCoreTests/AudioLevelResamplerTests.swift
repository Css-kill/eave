import Testing
@testable import NotchCommandCenterCore

@Suite("Audio level resampling")
struct AudioLevelResamplerTests {
    @Test("stretches samples across more bars by interpolating")
    func stretchesSamples() {
        #expect(AudioLevelResampler.resample([0, 1], to: 3) == [0, 0.5, 1])
        #expect(AudioLevelResampler.resample([0.2, 0.4, 0.6], to: 3) == [0.2, 0.4, 0.6])
        #expect(AudioLevelResampler.resample([0.5], to: 4) == [0.5, 0.5, 0.5, 0.5])
        #expect(AudioLevelResampler.resample([], to: 2) == [0, 0])
        #expect(AudioLevelResampler.resample([0.3, 0.9], to: 0).isEmpty)
    }

    @Test("the resting wave is low but never flat")
    func restingWaveIsLow() {
        let resting = AudioLevelResampler.resting(count: 40)
        #expect(resting.count == 40)
        #expect(resting.allSatisfy { $0 >= 0.1 && $0 <= 0.25 })
        #expect(Set(resting).count > 1)
    }
}
