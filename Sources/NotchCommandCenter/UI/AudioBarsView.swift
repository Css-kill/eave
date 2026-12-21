import NotchCommandCenterCore
import SwiftUI

/// Live level bars. Flat fill, no glow: the only colour is the tint, which
/// callers take from the current artwork.
struct AudioBarsView: View {
    let samples: [Double]
    let isActive: Bool
    var maxHeight: CGFloat
    var tint: Color = NotchTheme.textPrimary
    var barCount: Int = 4
    var barWidth: CGFloat = 2.5
    var spacing: CGFloat = 2.5

    /// While active the bars keep moving on their own; the samples, which
    /// arrive about once a second, only set how high each bar reaches.
    /// Off for still shapes such as the paused wave.
    var moves = true

    var body: some View {
        // Continuous motion is skipped when Reduce Motion is on.
        if isActive, moves, !NotchMotion.reduceMotion {
            TimelineView(.animation(minimumInterval: Self.frameInterval)) { context in
                bars(
                    AudioBarMotion.heights(
                        levels: samples,
                        count: barCount,
                        time: context.date.timeIntervalSinceReferenceDate
                    ),
                    // Glide from frame to frame rather than step.
                    easing: .linear(duration: Self.frameInterval)
                )
            }
        } else {
            bars(samples, easing: NotchMotion.animation(.dataUpdate))
        }
    }

    private static let frameInterval: TimeInterval = 0.14

    private func bars(_ samples: [Double], easing: Animation?) -> some View {
        HStack(alignment: .center, spacing: spacing) {
            ForEach(0..<barCount, id: \.self) { index in
                Capsule(style: .continuous)
                    .fill(isActive ? tint : NotchTheme.textTertiary)
                    .frame(width: barWidth, height: barHeight(at: index, in: samples))
            }
        }
        .frame(height: maxHeight, alignment: .center)
        .animation(easing, value: samples.prefix(barCount).map { $0 })
        .animation(NotchMotion.animation(.ambientFade), value: isActive)
        .accessibilityHidden(true)
    }

    private func barHeight(at index: Int, in samples: [Double]) -> CGFloat {
        guard isActive, samples.indices.contains(index) else { return barWidth }
        let clamped = min(1, max(0, abs(samples[index])))
        return barWidth + max(0, maxHeight - barWidth) * CGFloat(clamped)
    }
}

/// Level bars that fill whatever width they get, as many bars as fit. The
/// samples are stretched to the bar count; while paused it rests as a low,
/// still wave rather than a row of dots.
struct AudioWaveStrip: View {
    let samples: [Double]
    let isPlaying: Bool
    var tint: Color
    var height: CGFloat = 26
    var barWidth: CGFloat = 3
    var spacing: CGFloat = 3

    var body: some View {
        GeometryReader { proxy in
            let count = max(1, Int((proxy.size.width + spacing) / (barWidth + spacing)))
            AudioBarsView(
                samples: isPlaying
                    ? AudioLevelResampler.resample(samples, to: count)
                    : AudioLevelResampler.resting(count: count),
                isActive: true,
                maxHeight: height,
                tint: isPlaying ? tint : NotchTheme.textTertiary,
                barCount: count,
                barWidth: barWidth,
                spacing: spacing,
                moves: isPlaying
            )
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: height)
    }
}
