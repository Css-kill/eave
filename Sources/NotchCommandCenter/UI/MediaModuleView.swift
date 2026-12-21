import AppKit
import NotchCommandCenterCore
import SwiftUI

struct MediaModuleView: View {
    let model: AppModel
    var artworkNamespace: Namespace.ID? = nil
    @State private var scrubPreview: TimeInterval?
    /// Sideways drag on the artwork, for switching apps.
    @State private var artworkDrag: CGFloat = 0
    /// Set while a drag is under way so the release does not also open the app.
    @State private var artworkWasDragged = false
    /// The side the incoming card enters from.
    @State private var cardEdge: Edge = .trailing
    /// A slider in the card is being dragged; the card swipe stands aside.
    @State private var isSliderDragging = false
    /// The current drag started on a slider or went vertical: not a swipe.
    @State private var swipeCancelled = false
    @State private var dotsHovered = false
    @State private var hoveredDot: String?
    @Environment(\.notchStage) private var stage

    /// The player row: the artwork's side, and the column beside it.
    private var columnHeight: CGFloat {
        CGFloat(MediaControlLayout.columnHeight(
            contentHeight: Double(stage.contentHeight),
            hasPageDots: canSwitchSource
        ))
    }

    private var lyricLineCount: Int {
        MediaControlLayout.lyricLineCount(columnHeight: Double(columnHeight))
    }

    var body: some View {
        Group {
            if track.playbackState == .unavailable {
                NotchEmptyState(
                    symbol: "music.note",
                    title: L10n.text(.emptyNothingPlayingTitle),
                    message: L10n.text(.emptyNothingPlayingMessage)
                )
            } else {
                VStack(spacing: canSwitchSource ? 6 : 0) {
                    switchablePlayer
                    if canSwitchSource {
                        // In the layout, not the bottom margin: the margin
                        // can fall under the surface's edge, where the dots
                        // are cut off and cannot be clicked.
                        pageDots
                            .frame(height: Self.pageDotsRowHeight)
                    }
                }
            }
        }
        .padding(.horizontal, NotchTheme.contentInset)
        .padding(.bottom, canSwitchSource && track.playbackState != .unavailable ? 4 : NotchTheme.contentBottomInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private static let pageDotsRowHeight: CGFloat = 16

    private var switchablePlayer: some View {
                playerView
                    .id(model.media.currentSourceKey)
                    .transition(.asymmetric(
                        insertion: .move(edge: cardEdge).combined(with: .opacity),
                        removal: .move(edge: cardEdge == .trailing ? .leading : .trailing).combined(with: .opacity)
                    ))
                    .offset(x: artworkDrag)
                    // Simultaneous so a swipe can start on the artwork or a
                    // button too; with three-finger drag on, a three-finger
                    // swipe arrives as this drag. With one source only the
                    // swipe is off: `.none` would also switch off every
                    // button inside, so the transport stopped responding.
                    .simultaneousGesture(sourceSwipe, including: canSwitchSource ? .all : .subviews)
    }

    private var track: MediaTrack {
        model.media.track
    }

    private var accent: Color {
        model.media.accentColor
    }

    private var isPlaying: Bool {
        track.playbackState == .playing
    }

    /// Artwork on the left. On the right: title and volume, a level strip
    /// across the middle, and one capsule along the bottom holding the
    /// transport and the timeline together.
    private var playerView: some View {
        HStack(alignment: .top, spacing: CGFloat(MediaControlLayout.artworkSpacing)) {
            artwork

            VStack(alignment: .leading, spacing: 0) {
                header
                Spacer(minLength: CGFloat(MediaControlLayout.headerGap))
                // Lyrics take the strip's place when a song has them; a
                // short panel keeps the controls and drops the strip.
                if !track.isAudioOnly, let lyrics = model.media.lyrics, lyricLineCount > 0 {
                    LyricsStripView(
                        lyrics: lyrics,
                        position: displayedPosition,
                        isPlaying: isPlaying && scrubPreview == nil,
                        offset: model.settings.lyricsOffset,
                        lineCount: lyricLineCount
                    )
                    Spacer(minLength: 0)
                } else if track.isAudioOnly || MediaControlLayout.showsWaveStrip(columnHeight: Double(columnHeight)) {
                    waveStrip
                    Spacer(minLength: CGFloat(MediaControlLayout.waveGap))
                }
                if !track.isAudioOnly {
                    controlCapsule
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        // The artwork is as tall as the row; the controls stay level with it.
        .frame(height: columnHeight)
    }

    // MARK: Artwork

    private var artwork: some View {
        Group {
            if MediaSourceApplicationResolver.canOpen(track: track) {
                Button {
                    guard !artworkWasDragged else { return }
                    model.media.openSourceApplication()
                } label: {
                    artworkSurface
                }
                .buttonStyle(NotchPressStyle())
                .help(openSourceHelp)
                .accessibilityLabel(Text(openSourceHelp))
            } else {
                artworkSurface
            }
        }
        .modifier(ArtworkMatchModifier(namespace: artworkNamespace))
    }

    // MARK: Switching apps

    private var canSwitchSource: Bool {
        model.media.sources.count > 1
    }

    /// One dot per playing app, like a page control; the shown card's dot
    /// is a short bar. Every dot owns a fixed-width slot and the whole row is
    /// one target: hover and clicks find the dot by position, so the dots can
    /// grow and move without a click landing between two small buttons.
    private var pageDots: some View {
        let sources = model.media.sources
        let current = model.media.currentSourceKey
        let slot = Self.pageDotSlotWidth
        let dotHeight: CGFloat = dotsHovered ? 7 : 5
        return HStack(spacing: 0) {
            ForEach(sources, id: \.sourceKey) { source in
                let key = source.sourceKey
                let isCurrent = key == current
                let isHovered = hoveredDot == key
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(isCurrent ? 0.95 : (isHovered ? 0.75 : 0.3)))
                    .frame(width: isCurrent ? dotHeight * 2.6 : dotHeight, height: dotHeight)
                    .frame(width: slot, height: Self.pageDotsRowHeight)
            }
        }
        .frame(width: slot * CGFloat(sources.count), height: Self.pageDotsRowHeight)
        .background {
            Capsule(style: .continuous)
                .fill(Color.white.opacity(dotsHovered ? 0.1 : 0))
                .padding(.horizontal, -4)
        }
        .contentShape(Rectangle())
        .onContinuousHover(coordinateSpace: .local) { phase in
            switch phase {
            case .active(let location):
                dotsHovered = true
                hoveredDot = sourceKey(atDotX: location.x)
            case .ended:
                dotsHovered = false
                hoveredDot = nil
            }
        }
        .gesture(
            SpatialTapGesture(coordinateSpace: .local).onEnded { value in
                if let key = sourceKey(atDotX: value.location.x) {
                    switchSource(to: key)
                }
            }
        )
        // The app name sits beside the row so it never moves the targets.
        .overlay(alignment: .leading) {
            if dotsHovered,
               let source = sources.first(where: { $0.sourceKey == (hoveredDot ?? current) }) {
                Text(source.sourceName)
                    .font(.notchCaption)
                    .foregroundStyle(NotchTheme.textSecondary)
                    .lineLimit(1)
                    .fixedSize()
                    .offset(x: slot * CGFloat(sources.count) + 8)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L10n.text(.mediaSwitchSource, track.sourceName)))
        .accessibilityAdjustableAction { direction in
            let offset = direction == .increment ? 1 : -1
            if let key = MediaSourceSelection.step(from: current, in: sources, by: offset) {
                switchSource(to: key)
            }
        }
        .animation(NotchMotion.animation(.hoverReveal), value: dotsHovered)
        .animation(NotchMotion.animation(.hoverReveal), value: hoveredDot)
        .animation(NotchMotion.animation(.dataUpdate), value: current)
    }

    private static let pageDotSlotWidth: CGFloat = 22

    private func sourceKey(atDotX x: CGFloat) -> String? {
        let sources = model.media.sources
        guard !sources.isEmpty else { return nil }
        let index = Int((x / Self.pageDotSlotWidth).rounded(.down))
        return sources[min(max(index, 0), sources.count - 1)].sourceKey
    }

    /// Slides the card out toward the side the next one comes from.
    private func switchSource(to key: String) {
        let keys = model.media.sources.map(\.sourceKey)
        guard key != model.media.currentSourceKey else { return }
        let from = keys.firstIndex(of: model.media.currentSourceKey) ?? 0
        let to = keys.firstIndex(of: key) ?? 0
        cardEdge = to >= from ? .trailing : .leading
        withAnimation(NotchMotion.animation(.surfaceResize)) {
            model.selectMediaSource(key)
        }
    }

    /// Drag the card sideways to the next or previous app. It follows the
    /// pointer with resistance, then slides over or springs back.
    private var sourceSwipe: some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { value in
                if isSliderDragging || model.media.isScrubbing {
                    swipeCancelled = true
                }
                guard canSwitchSource, !swipeCancelled else {
                    if artworkDrag != 0 {
                        withAnimation(NotchMotion.animation(.dataUpdate)) { artworkDrag = 0 }
                    }
                    return
                }
                let dx = value.translation.width
                guard abs(dx) > abs(value.translation.height) else { return }
                artworkWasDragged = true
                artworkDrag = dx.sign == .minus ? -min(40, -dx * 0.4) : min(40, dx * 0.4)
            }
            .onEnded { value in
                let dx = value.translation.width
                let cancelled = swipeCancelled
                swipeCancelled = false
                if canSwitchSource, !cancelled, artworkWasDragged, abs(dx) > 40,
                   let key = MediaSourceSelection.step(from: model.media.currentSourceKey, in: model.media.sources, by: dx < 0 ? 1 : -1) {
                    cardEdge = dx < 0 ? .trailing : .leading
                    artworkDrag = 0
                    withAnimation(NotchMotion.animation(.surfaceResize)) {
                        model.selectMediaSource(key)
                    }
                } else {
                    withAnimation(NotchMotion.animation(.dataUpdate)) {
                        artworkDrag = 0
                    }
                }
                // The artwork button's release arrives with this one.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    artworkWasDragged = false
                }
            }
    }

    private var artworkSurface: some View {
        let shape = RoundedRectangle(
            cornerRadius: CGFloat(MediaControlLayout.artworkCornerRadius),
            style: .continuous
        )

        return shape
            .fill(NotchTheme.fillHover)
            .overlay {
                if let image = model.media.artworkImage {
                    Image(nsImage: image)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFill()
                } else {
                    artworkPlaceholder
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if model.media.artworkImage != nil {
                    sourceApplicationBadge
                        .padding(6)
                }
            }
            .clipShape(shape)
            .contentShape(shape)
            // A square as tall as the content; the row caps how tall that is.
            .aspectRatio(1, contentMode: .fit)
    }

    /// Without artwork, the source app stands in: its icon on a wash of its
    /// own main colour, so the tile still reads as "this app".
    @ViewBuilder
    private var artworkPlaceholder: some View {
        let icon = MediaSourceApplicationResolver.icon(for: track)
        let wash = icon.flatMap { SourceIconAccent.color(for: $0, key: track.sourceBundleIdentifier ?? track.sourceName) }
            ?? FeatureID.media.tint
        ZStack {
            LinearGradient(
                colors: [wash.opacity(0.55), wash.opacity(0.10)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            if let icon {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 64, height: 64)
                    .shadow(color: .black.opacity(0.35), radius: 8, y: 3)
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
    }

    @ViewBuilder
    private var sourceApplicationBadge: some View {
        if let icon = MediaSourceApplicationResolver.icon(for: track) {
            Image(nsImage: icon)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(
                    width: CGFloat(MediaControlLayout.sourceBadgeSize),
                    height: CGFloat(MediaControlLayout.sourceBadgeSize)
                )
                .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
        }
    }

    // MARK: Title and volume

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(track.title)
                    .font(.notchTitle)
                    .foregroundStyle(NotchTheme.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)

                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.notchControl)
                        .foregroundStyle(NotchTheme.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            volumeControl
        }
    }

    private var volumeControl: some View {
        let isAvailable = model.media.systemVolume.isAvailable

        return HStack(spacing: 6) {
            Image(systemName: volumeSymbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isAvailable ? NotchTheme.textSecondary : NotchTheme.textDisabled)
                .frame(width: 18, alignment: .leading)

            NotchLevelBar(
                value: isAvailable ? model.media.systemVolume.displayedLevel : 0,
                tint: NotchTheme.textPrimary,
                onChange: isAvailable ? { setVolume($0) } : nil,
                onDragStateChange: { isSliderDragging = $0 }
            )
            .frame(width: CGFloat(MediaControlLayout.volumeTrackWidth))
        }
        .frame(height: 18)
        .help(volumeHelpText)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(volumeHelpText))
    }

    private func setVolume(_ fraction: Double) {
        model.setSystemVolume(VolumeLevelPlanner.level(locationX: fraction, width: 1))
    }

    // MARK: Level

    /// Fills the column so the middle is not empty. Apps that cannot be
    /// controlled have no capsule, so their strip is taller.
    private var waveStrip: some View {
        AudioWaveStrip(
            samples: model.media.audioLevel.samples,
            isPlaying: track.isAudioOnly || isPlaying,
            tint: track.isAudioOnly ? FeatureID.media.tint : accent,
            height: CGFloat(track.isAudioOnly ? MediaControlLayout.audioOnlyWaveHeight : MediaControlLayout.waveHeight)
        )
        .help(track.isAudioOnly ? L10n.text(.mediaAudioOnlyHint) : "")
    }

    // MARK: Controls

    /// Why the buttons are off; nil leaves each its own name.
    private var controlHint: String? {
        track.isControllable ? nil : L10n.text(.mediaNotControllableHint)
    }

    private var controlCapsule: some View {
        HStack(spacing: 2) {
            NotchIconButton(
                symbol: "backward.fill",
                accessibilityLabel: L10n.text(.previous),
                help: controlHint,
                size: CGFloat(MediaControlLayout.transportButtonSize),
                symbolSize: 13,
                tint: NotchTheme.textPrimary
            ) {
                model.performMediaAction(.previous)
            }
            .disabled(!track.isControllable)

            NotchIconButton(
                symbol: isPlaying ? "pause.fill" : "play.fill",
                accessibilityLabel: L10n.text(.playPause),
                help: controlHint,
                size: CGFloat(MediaControlLayout.primaryButtonSize),
                symbolSize: 15,
                style: .solid
            ) {
                model.performMediaAction(.playPause)
            }
            .disabled(!track.isControllable)

            NotchIconButton(
                symbol: "forward.fill",
                accessibilityLabel: L10n.text(.nowPlayingNext),
                help: controlHint,
                size: CGFloat(MediaControlLayout.transportButtonSize),
                symbolSize: 13,
                tint: NotchTheme.textPrimary
            ) {
                model.performMediaAction(.next)
            }
            .disabled(!track.isControllable)

            progressRow
                .padding(.leading, 8)
        }
        .padding(.leading, 5)
        .padding(.trailing, 14)
        .frame(height: CGFloat(MediaControlLayout.capsuleHeight))
        .background(Color.white.opacity(0.08), in: Capsule(style: .continuous))
    }

    // MARK: Progress

    private var progressRow: some View {
        HStack(spacing: 7) {
            Text(timeLabel(displayedPosition))
                .frame(width: CGFloat(MediaControlLayout.timeLabelWidth), alignment: .leading)

            NotchLevelBar(
                value: displayedProgress,
                tint: accent,
                animation: scrubPreview == nil && isPlaying ? NotchMotion.animation(.liveProgress) : nil,
                onChange: track.isControllable ? { scrub(to: $0) } : nil,
                onEnded: { finishScrub(at: $0) },
                onDragStateChange: { isSliderDragging = $0 }
            )

            Text("-\(timeLabel(max(0, track.duration - displayedPosition)))")
                .frame(width: CGFloat(MediaControlLayout.timeLabelWidth + 4), alignment: .trailing)
                .lineLimit(1)
        }
        .font(.notchCaptionDigits)
        .foregroundStyle(NotchTheme.textSecondary)
        .lineLimit(1)
    }

    private func scrub(to fraction: Double) {
        guard track.duration > 0 else { return }
        let target = MediaSeekPlanner.targetPosition(progress: fraction, duration: track.duration)
        scrubPreview = target
        model.setScrubbing(true)
        model.media.previewPosition(target)
    }

    private func finishScrub(at fraction: Double) {
        guard track.duration > 0 else {
            scrubPreview = nil
            model.setScrubbing(false)
            return
        }
        let target = MediaSeekPlanner.targetPosition(progress: fraction, duration: track.duration)
        scrubPreview = nil
        model.seekMedia(to: target)
    }

    // MARK: Text

    private var subtitle: String {
        var artist = track.artist.isEmpty ? track.sourceName : track.artist
        // "System" means the publisher did not say who it is: say nothing.
        if artist.caseInsensitiveCompare("System") == .orderedSame { artist = "" }
        guard !track.album.isEmpty else { return artist }
        return artist.isEmpty ? track.album : "\(artist) — \(track.album)"
    }

    private var openSourceHelp: String {
        L10n.text(.openSourceApp, track.sourceName)
    }

    private var displayedPosition: TimeInterval {
        scrubPreview ?? track.position
    }

    private var displayedProgress: Double {
        guard track.duration > 0 else { return 0 }
        return min(1, max(0, displayedPosition / track.duration))
    }

    private var volumeHelpText: String {
        guard model.media.systemVolume.isAvailable else { return L10n.text(.volumeUnavailable) }
        let percent = Int((model.media.systemVolume.displayedLevel * 100).rounded())
        return "\(L10n.text(.settingVolume)) \(percent)%"
    }

    private var volumeSymbol: String {
        guard model.media.systemVolume.isAvailable else { return "speaker.slash.fill" }
        let level = model.media.systemVolume.displayedLevel
        if model.media.systemVolume.muted || level <= 0 {
            return "speaker.slash.fill"
        }
        if level < 0.34 {
            return "speaker.wave.1.fill"
        }
        if level < 0.68 {
            return "speaker.wave.2.fill"
        }
        return "speaker.wave.3.fill"
    }

    private func timeLabel(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds > 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

/// A wash of the artwork's colour rising from the lower-left corner. The
/// upper part of the surface stays pure black so it still reads as the notch.
struct MediaAmbientBackdrop: View {
    let model: AppModel

    var body: some View {
        GeometryReader { proxy in
            if let accent = model.media.accent, model.media.track.artworkData != nil {
                RadialGradient(
                    colors: [accent.swiftUIColor.opacity(isPlaying ? 0.30 : 0.16), .clear],
                    center: UnitPoint(x: 0.14, y: 1.02),
                    startRadius: 0,
                    endRadius: proxy.size.width * 0.60
                )
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.20),
                            .init(color: .black, location: 0.75)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .transition(.opacity)
            }
        }
        .animation(NotchMotion.animation(.ambientFade), value: isPlaying)
        .animation(NotchMotion.animation(.ambientFade), value: model.media.accent)
        .allowsHitTesting(false)
    }

    private var isPlaying: Bool {
        model.media.track.playbackState == .playing
    }
}

/// The main colour of an app icon, worked out once per app.
@MainActor
private enum SourceIconAccent {
    private static var cache: [String: Color] = [:]

    static func color(for icon: NSImage, key: String) -> Color? {
        if let cached = cache[key] {
            return cached
        }
        guard let data = icon.tiffRepresentation,
              let accent = ArtworkAccentExtractor.accent(from: data)
        else { return nil }
        let color = accent.swiftUIColor
        cache[key] = color
        return color
    }
}
