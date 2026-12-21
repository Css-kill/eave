import Foundation

/// Keeps level bars moving between level updates, which arrive about once
/// a second. Each bar follows its own pair of out-of-step waves; the level,
/// when there is one, sets how high that bar may reach.
public enum AudioBarMotion {
    /// Heights in 0...1 for `count` bars at `time` (seconds).
    public static func heights(levels: [Double], count: Int, time: TimeInterval) -> [Double] {
        guard count > 0 else { return [] }
        let hasSignal = levels.prefix(count).contains { abs($0) > 0.02 }
        return (0..<count).map { index in
            let i = Double(index)
            let wave = abs(sin(time * 2.3 + i * 0.85) * cos(time * 1.1 + i * 0.37))
            // 0.26...1: never flat, never every bar at full height.
            let motion = 0.26 + 0.74 * wave
            let envelope: Double
            if hasSignal, levels.indices.contains(index) {
                envelope = min(1, max(0.35, abs(levels[index]) * 1.25))
            } else {
                envelope = 0.8
            }
            return min(1, envelope * motion)
        }
    }
}
