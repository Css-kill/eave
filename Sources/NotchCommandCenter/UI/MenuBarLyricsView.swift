import NotchCommandCenterCore
import SwiftUI

/// The line being sung, in a black capsule in the middle of another
/// display's menu bar. Black like the notch, so it reads the same on a
/// light or a dark menu bar.
struct MenuBarLyricsView: View {
    let model: AppModel
    let capsuleHeight: CGFloat
    let maxWidth: CGFloat

    private var track: MediaTrack { model.media.track }

    var body: some View {
        Group {
            // No clock without lyrics: it would redraw an empty panel ten
            // times a second for every song that has none.
            if model.media.lyrics != nil {
                LyricsClockView(
                    position: track.position,
                    isPlaying: track.playbackState == .playing,
                    offset: model.settings.lyricsOffset
                ) { time in
                    capsule(line: LyricsTimeline.shownLine(
                        at: time,
                        in: model.media.lyrics,
                        isPlaying: track.playbackState == .playing
                    ))
                }
            }
        }
        // Caps the proposal, not the capsule: the capsule hugs its line.
        .frame(maxWidth: maxWidth, maxHeight: .infinity)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func capsule(line: Int?) -> some View {
        ZStack {
            if let line, let lyrics = model.media.lyrics, lyrics.lines.indices.contains(line) {
                ZStack {
                    Text(lyrics.lines[line].text)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .truncationMode(.tail)
                        .id(line)
                        // The new line rises in as the sung one leaves upward,
                        // as on the media page.
                        .transition(.asymmetric(
                            insertion: .move(edge: .bottom).combined(with: .opacity),
                            removal: .move(edge: .top).combined(with: .opacity)
                        ))
                }
                .padding(.horizontal, 10)
                .frame(height: capsuleHeight)
                .background(Capsule(style: .continuous).fill(Color.black))
                .clipShape(Capsule(style: .continuous))
                .transition(.opacity)
            }
        }
        .animation(NotchMotion.animation(.dataUpdate), value: line)
    }
}
