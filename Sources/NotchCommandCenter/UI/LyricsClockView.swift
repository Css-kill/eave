import NotchCommandCenterCore
import SwiftUI

/// Hands its content the time to show lyrics for. Positions arrive about
/// once a second; between them the clock runs on its own every 0.1 s while
/// playing, so lines change when they are sung.
struct LyricsClockView<Content: View>: View {
    let position: TimeInterval
    let isPlaying: Bool
    /// Seconds to show lines early, from settings.
    let offset: TimeInterval
    @ViewBuilder let content: (TimeInterval) -> Content

    /// When `position` last changed.
    @State private var anchor = Anchor(position: 0, date: .distantPast)

    private struct Anchor: Equatable {
        var position: TimeInterval
        var date: Date
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.1, paused: !isPlaying)) { context in
            content(time(now: context.date))
        }
        .onAppear { anchor = Anchor(position: position, date: .now) }
        .onChange(of: position) { _, newValue in
            anchor = Anchor(position: newValue, date: .now)
        }
    }

    private func time(now: Date) -> TimeInterval {
        // Until the change above lands, the new position is the best guess.
        let base = anchor.position == position ? anchor : Anchor(position: position, date: now)
        return LyricsTimeline.clock(position: base.position, at: base.date, now: now, isPlaying: isPlaying, offset: offset)
    }
}
