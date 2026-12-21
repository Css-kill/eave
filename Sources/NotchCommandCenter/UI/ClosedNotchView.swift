import AppKit
import NotchCommandCenterCore
import SwiftUI

/// The resting surface: the notch with a wing on each side. The left wing
/// names what is running, the right wing shows its live value. A hover
/// preview keeps the band and adds one row of detail underneath it.
struct ClosedNotchView: View {
    let model: AppModel
    let geometry: NotchGeometry
    var isPreview: Bool = false
    var artworkNamespace: Namespace.ID? = nil

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                leftWing
                    .frame(width: wingWidth, height: bandHeight, alignment: .leading)

                centerBand
                    .frame(width: CGFloat(geometry.notchWidth), height: bandHeight)

                rightWing
                    .frame(width: wingWidth, height: bandHeight, alignment: .trailing)
            }

            if isPreview {
                previewRow
                    .padding(.horizontal, 14)
                    .frame(height: CGFloat(NotchSurfaceLayout.hoverPreviewRowHeight))
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(NotchMotion.animation(.surfacePreview), value: model.closedActivity.kind)
    }

    // MARK: Wings

    @ViewBuilder
    private var leftWing: some View {
        switch model.closedActivity {
        case .media, .mediaWithTimer:
            if !isPreview {
                artwork(size: 20, cornerRadius: 6)
                    .padding(.leading, edgeInset)
                    .transition(wingTransition(.leading))
            }
        case .timer:
            Image(systemName: "timer")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(NotchTheme.textSecondary)
                .frame(width: 20, height: 20)
                .padding(.leading, edgeInset)
                .transition(wingTransition(.leading))
        case .idle:
            Color.clear
        }
    }

    @ViewBuilder
    private var rightWing: some View {
        switch model.closedActivity {
        case .media(let track):
            AudioBarsView(
                samples: model.media.audioLevel.samples,
                isActive: track.playbackState == .playing,
                maxHeight: 14,
                tint: model.media.accentColor
            )
            .padding(.trailing, edgeInset + 2)
            .transition(wingTransition(.trailing))
        case .timer(let remaining), .mediaWithTimer(_, let remaining):
            Text(Formatters.duration(Int(ceil(remaining))))
                .font(.system(size: 13, weight: .semibold).monospacedDigit())
                .foregroundStyle(NotchTheme.textPrimary)
                .lineLimit(1)
                .fixedSize()
                .contentTransition(.numericText(countsDown: true))
                .padding(.trailing, edgeInset)
                .transition(wingTransition(.trailing))
        case .idle:
            Color.clear
        }
    }

    /// On a display without a notch the band is ordinary screen, so it
    /// carries the track name instead of staying empty.
    @ViewBuilder
    private var centerBand: some View {
        if geometry.hasNotch {
            Color.clear
                .accessibilityHidden(true)
        } else {
            switch model.closedActivity {
            case .media(let track), .mediaWithTimer(let track, _):
                if !isPreview {
                    VStack(spacing: 0) {
                        Text(track.title)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(NotchTheme.textPrimary)
                            .lineLimit(1)
                            .truncationMode(.tail)

                        Text(artistLine(for: track))
                            .font(.system(size: 10, weight: .regular))
                            .foregroundStyle(NotchTheme.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 8)
                    .transition(.opacity)
                }
            case .timer, .idle:
                Color.clear
                    .accessibilityHidden(true)
            }
        }
    }

    // MARK: Hover preview

    @ViewBuilder
    private var previewRow: some View {
        switch model.closedActivity {
        case .media(let track), .mediaWithTimer(let track, _):
            HStack(spacing: 10) {
                artwork(size: 32, cornerRadius: 9)

                VStack(alignment: .leading, spacing: 1) {
                    Text(track.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(NotchTheme.textPrimary)
                        .lineLimit(1)

                    Text(artistLine(for: track))
                        .font(.notchCaption)
                        .foregroundStyle(NotchTheme.textSecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if !track.isAudioOnly, track.isControllable {
                HStack(spacing: 2) {
                    previewButton("backward.fill", label: L10n.text(.previous)) {
                        model.performMediaAction(.previous)
                    }
                    previewButton(
                        track.playbackState == .playing ? "pause.fill" : "play.fill",
                        label: L10n.text(.playPause)
                    ) {
                        model.performMediaAction(.playPause)
                    }
                    previewButton("forward.fill", label: L10n.text(.nowPlayingNext)) {
                        model.performMediaAction(.next)
                    }
                }
                }
            }
        case .timer(let remaining):
            HStack(spacing: 10) {
                Text(Formatters.duration(Int(ceil(remaining))))
                    .font(.notchNumeral(28))
                    .foregroundStyle(NotchTheme.textPrimary)
                    .contentTransition(.numericText(countsDown: true))

                Spacer(minLength: 0)

                Button(L10n.text(.stop)) {
                    model.cancelTimer()
                }
                .buttonStyle(NotchPillButtonStyle(role: .destructive, height: 26))
            }
        case .idle:
            HStack(spacing: 8) {
                Text(TodayDatePresentation.monthDayLabel(for: Date()))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(NotchTheme.textPrimary)

                Text(TodayDatePresentation.weekdayLabel(for: Date()))
                    .font(.notchControl)
                    .foregroundStyle(NotchTheme.textSecondary)

                Spacer(minLength: 0)
            }
        }
    }

    private func previewButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        NotchIconButton(
            symbol: symbol,
            accessibilityLabel: label,
            size: 28,
            symbolSize: 13,
            tint: NotchTheme.textPrimary,
            action: action
        )
    }

    // MARK: Pieces

    private func artwork(size: CGFloat, cornerRadius: CGFloat) -> some View {
        NotchArtworkThumbnail(
            image: model.media.artworkImage,
            size: size,
            cornerRadius: cornerRadius,
            fallbackIcon: MediaSourceApplicationResolver.icon(for: model.media.track)
        )
            .modifier(ArtworkMatchModifier(namespace: artworkNamespace))
    }

    private func artistLine(for track: MediaTrack) -> String {
        track.artist.isEmpty ? track.sourceName : track.artist
    }

    private func wingTransition(_ edge: Edge) -> AnyTransition {
        .asymmetric(
            insertion: NotchMotion.transition(.surfacePreview, edge: edge),
            removal: .opacity
        )
    }

    private var wingWidth: CGFloat {
        if isPreview {
            return CGFloat(NotchSurfaceLayout.hoverPreviewWingWidth(
                dimensions: model.settings.dimensions,
                activity: model.closedActivity
            ))
        }
        return CGFloat(NotchSurfaceLayout.closedWingWidth(
            dimensions: model.settings.dimensions,
            activity: model.closedActivity
        ))
    }

    private var bandHeight: CGFloat {
        geometry.hasNotch
            ? CGFloat(geometry.notchHeight)
            : CGFloat(model.settings.dimensions.closedHeight)
    }

    private var edgeInset: CGFloat { 10 }
}
