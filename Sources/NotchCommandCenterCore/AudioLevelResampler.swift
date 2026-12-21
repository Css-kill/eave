import Foundation

/// Stretches or squeezes a row of level samples to fit any number of bars.
public enum AudioLevelResampler {
    /// Linear interpolation across the samples; the first and last bars keep
    /// the first and last samples.
    public static func resample(_ samples: [Double], to count: Int) -> [Double] {
        guard count > 0 else { return [] }
        guard samples.count > 1 else {
            return Array(repeating: samples.first ?? 0, count: count)
        }
        guard count > 1 else { return [samples[0]] }
        let last = Double(samples.count - 1)
        return (0..<count).map { index in
            let position = Double(index) / Double(count - 1) * last
            let lower = Int(position.rounded(.down))
            let upper = min(samples.count - 1, lower + 1)
            let fraction = position - Double(lower)
            return samples[lower] * (1 - fraction) + samples[upper] * fraction
        }
    }

    /// A still, low wave shown while paused, so the row keeps its shape
    /// instead of collapsing to dots.
    public static func resting(count: Int) -> [Double] {
        (0..<count).map { index in
            let i = Double(index)
            return 0.12 + 0.1 * abs(sin(i * 0.55) * cos(i * 0.21))
        }
    }
}
