import NotchCommandCenterCore
import SwiftUI

/// The module tabs: one capsule track, icons only, with the selected module
/// widening to show its name.
struct ModuleSelectorView: View {
    let model: AppModel
    let namespace: Namespace.ID

    private var modules: [FeatureID] {
        FeatureID.allCases.filter { model.settings.isEnabled($0) }
    }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(modules) { module in
                ModuleTabButton(
                    module: module,
                    isSelected: model.selectedModule == module,
                    namespace: namespace
                ) {
                    model.selectModule(module)
                }
            }
        }
        .padding(3)
        .background(NotchTheme.fill, in: Capsule(style: .continuous))
        .animation(NotchMotion.animation(.moduleSwitch), value: model.selectedModule)
    }
}

extension FeatureID {
    /// Each module keeps one colour, used for its tab and its highlights, so
    /// the surface stays black while every page is recognisable at a glance.
    var tint: Color {
        switch self {
        case .media:
            return Color(red: 1.00, green: 0.22, blue: 0.37)
        case .stats:
            return Color(red: 0.19, green: 0.82, blue: 0.35)
        case .today:
            return Color(red: 1.00, green: 0.27, blue: 0.23)
        case .timer:
            return Color(red: 1.00, green: 0.62, blue: 0.04)
        case .clipboard:
            return Color(red: 0.39, green: 0.82, blue: 1.00)
        case .fileShelf:
            return Color(red: 0.04, green: 0.52, blue: 1.00)
        case .colorPicker:
            return Color(red: 0.75, green: 0.35, blue: 0.95)
        }
    }

    var symbolName: String {
        switch self {
        case .media:
            return "music.note"
        case .stats:
            return "waveform.path.ecg"
        case .today:
            return "calendar"
        case .timer:
            return "timer"
        case .clipboard:
            return "doc.on.clipboard"
        case .fileShelf:
            return "folder"
        case .colorPicker:
            return "eyedropper"
        }
    }
}

private struct ModuleTabButton: View {
    let module: FeatureID
    let isSelected: Bool
    let namespace: Namespace.ID
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: module.symbolName)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(isSelected || isHovered ? module.tint : NotchTheme.textSecondary)
                    .frame(width: 20, height: 20)

                if isSelected {
                    Text(module.displayName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(NotchTheme.textPrimary)
                        .lineLimit(1)
                        .fixedSize()
                        .transition(.opacity)
                }
            }
            .padding(.leading, isSelected ? 9 : 8)
            .padding(.trailing, isSelected ? 12 : 8)
            .frame(height: 30)
            .background {
                if isSelected {
                    Capsule(style: .continuous)
                        .fill(module.tint.opacity(0.20))
                        .matchedGeometryEffect(id: "module-selection", in: namespace)
                } else if isHovered {
                    Capsule(style: .continuous)
                        .fill(NotchTheme.fillHover)
                }
            }
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .help(module.displayName)
        .accessibilityLabel(Text(module.displayName))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .onHover { isHovered = $0 }
        .animation(NotchMotion.animation(.hoverReveal), value: isHovered)
    }

}

/// Pin and settings, plus the drag handle on displays without a notch.
struct NotchSurfaceControls: View {
    let model: AppModel
    let showsDragHandle: Bool
    let dragHandleHandler: (NotchSurfaceDragHandlePhase) -> Void

    var body: some View {
        HStack(spacing: 2) {
            if showsDragHandle {
                SurfaceDragHandle(handler: dragHandleHandler)
            }

            NotchIconButton(
                symbol: model.isPinned ? "pin.fill" : "pin",
                accessibilityLabel: model.isPinned ? L10n.text(.menuUnpinNotch) : L10n.text(.menuPinNotch),
                size: 24,
                symbolSize: 12,
                tint: model.isPinned ? NotchTheme.textPrimary : NotchTheme.textSecondary
            ) {
                model.togglePinned()
            }

            NotchIconButton(
                symbol: "slider.horizontal.3",
                accessibilityLabel: L10n.text(.menuSettings),
                size: 24,
                symbolSize: 12
            ) {
                model.openSettings()
            }
        }
    }
}

private struct SurfaceDragHandle: View {
    let handler: (NotchSurfaceDragHandlePhase) -> Void
    @State private var isDragging = false

    var body: some View {
        Image(systemName: "arrow.left.and.right")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(isDragging ? NotchTheme.textPrimary : NotchTheme.textSecondary)
            .frame(width: 24, height: 24)
            .background(isDragging ? NotchTheme.fillSelected : .clear, in: Circle())
            .contentShape(Circle())
            .help(L10n.text(.dragToMove))
            .accessibilityLabel(L10n.text(.dragToMove))
            .accessibilityAddTraits(.isButton)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !isDragging else { return }
                        isDragging = true
                        handler(.began)
                    }
                    .onEnded { _ in
                        isDragging = false
                        handler(.ended)
                    }
            )
            .animation(NotchMotion.animation(.hoverReveal), value: isDragging)
    }
}

/// Activities that are running but not on screen, shown beside the notch so
/// switching modules never hides that music is playing or a timer is counting.
struct NotchBackgroundActivityChips: View {
    let model: AppModel

    var body: some View {
        HStack(spacing: 10) {
            if let track = backgroundTrack {
                Button {
                    model.selectModule(.media)
                } label: {
                    HStack(spacing: 6) {
                        NotchArtworkThumbnail(image: model.media.artworkImage, size: 18, cornerRadius: 5)
                        AudioBarsView(
                            samples: model.media.audioLevel.samples,
                            isActive: track.playbackState == .playing,
                            maxHeight: 14,
                            tint: model.media.accentColor
                        )
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(NotchPressStyle())
                .help(track.title)
                .accessibilityLabel(Text(track.title))
                .transition(.opacity)
            }

            if let remaining = backgroundTimerRemaining {
                Button {
                    model.selectModule(.timer)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "timer")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(NotchTheme.textSecondary)
                        Text(Formatters.duration(Int(ceil(remaining))))
                            .font(.system(size: 12, weight: .semibold).monospacedDigit())
                            .foregroundStyle(NotchTheme.textPrimary)
                            .contentTransition(.numericText(countsDown: true))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(NotchPressStyle())
                .transition(.opacity)
            }
        }
        .animation(NotchMotion.animation(.hoverReveal), value: model.selectedModule)
    }

    private var backgroundTrack: MediaTrack? {
        guard model.selectedModule != .media else { return nil }
        switch model.closedActivity {
        case .media(let track), .mediaWithTimer(let track, _):
            return track
        case .timer, .idle:
            return nil
        }
    }

    private var backgroundTimerRemaining: TimeInterval? {
        guard model.selectedModule != .timer else { return nil }
        switch model.closedActivity {
        case .timer(let remaining), .mediaWithTimer(_, let remaining):
            return remaining
        case .media, .idle:
            return nil
        }
    }
}

/// Square artwork tile with a neutral placeholder.
struct NotchArtworkThumbnail: View {
    let image: NSImage?
    let size: CGFloat
    let cornerRadius: CGFloat
    /// Shown in place of missing artwork, e.g. the app that is playing.
    var fallbackIcon: NSImage? = nil

    var body: some View {
        ZStack {
            if image == nil, fallbackIcon != nil {
                Color.clear
            } else {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(NotchTheme.fillSelected)
            }
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
            } else if let fallbackIcon {
                Image(nsImage: fallbackIcon)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: max(9, size * 0.44), weight: .semibold))
                    .foregroundStyle(NotchTheme.textSecondary)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}
