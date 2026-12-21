import NotchCommandCenterCore
import SwiftUI

/// The line being sung, and the next one when there is room, where the
/// level strip otherwise sits. Its height never changes, so the header and
/// the controls stay put as lines come and go.
struct LyricsStripView: View {
    let lyrics: Lyrics
    let position: TimeInterval
    let isPlaying: Bool
    /// Seconds to show lines early, from settings.
    let offset: TimeInterval
    let lineCount: Int

    var body: some View {
        LyricsClockView(position: position, isPlaying: isPlaying, offset: offset) { time in
            strip(at: time)
        }
    }

    private func strip(at time: TimeInterval) -> some View {
        let timeline = LyricsTimeline.position(at: time, in: lyrics)

        return VStack(alignment: .leading, spacing: CGFloat(MediaControlLayout.lyricLineSpacing)) {
            line(timeline.current, font: .system(size: 14, weight: .semibold), color: NotchTheme.textPrimary)
            if lineCount >= 2 {
                line(timeline.next, font: .system(size: 12), color: NotchTheme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: CGFloat(MediaControlLayout.lyricsHeight(lineCount: lineCount)), alignment: .top)
        .clipped()
        .animation(NotchMotion.animation(.dataUpdate), value: timeline.current)
        .accessibilityElement(children: .combine)
    }

    /// One row is one fixed, clipped slot: the old and new text overlap in
    /// it while they swap, so a line never lands in the neighbouring row
    /// or outside the strip and then jumps into place.
    private func line(_ index: Int?, font: Font, color: Color) -> some View {
        ZStack(alignment: .leading) {
            Text(index.map { lyrics.lines[$0].text } ?? " ")
                .font(font)
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                // A new line rises in from below as the sung one leaves upward.
                .id(index ?? -1)
                .transition(.asymmetric(
                    insertion: .move(edge: .bottom).combined(with: .opacity),
                    removal: .move(edge: .top).combined(with: .opacity)
                ))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: CGFloat(MediaControlLayout.lyricLineHeight))
        .clipped()
    }
}
