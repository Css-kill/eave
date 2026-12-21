import Foundation

public enum AudioLevelSynthesizer {
    public static func snapshot(for mediaTrack: MediaTrack, sampleCount: Int = 18) -> AudioLevelSnapshot {
        guard mediaTrack.playbackState == .playing else {
            return AudioLevelSnapshot(inputLevel: 0, outputLevel: 0, samples: Array(repeating: 0, count: max(0, sampleCount)))
        }

        let phase = max(0, mediaTrack.position)
        let normalizedProgress = mediaTrack.duration > 0 ? mediaTrack.progress : 0.5
        let base = 0.34 + 0.22 * sin(phase * 1.3) + 0.10 * cos(phase * 0.37 + normalizedProgress)
        let outputLevel = min(1, max(0.18, abs(base)))

        let samples = (0..<max(0, sampleCount)).map { index in
            let offset = Double(index)
            let primary = sin(phase * 1.90 + offset * 0.74)
            let secondary = sin(phase * 0.71 + offset * 1.37) * 0.36
            let shimmer = sin((phase + offset) * 2.73) * 0.12
            return (primary + secondary + shimmer) * outputLevel
        }

        return AudioLevelSnapshot(inputLevel: 0, outputLevel: outputLevel, samples: samples)
    }
}
