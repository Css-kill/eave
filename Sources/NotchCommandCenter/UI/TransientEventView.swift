import AppKit
import NotchCommandCenterCore
import SwiftUI

/// A short-lived notice in the notch band. While it is up it owns both
/// wings: an icon on the left, the value on the right.
struct TransientEventView: View {
    let event: TransientEvent
    let geometry: NotchGeometry
    let wingWidth: CGFloat
    var accent: Color = NotchTheme.textPrimary

    var body: some View {
        HStack(spacing: 0) {
            leftWing
                .padding(.leading, edgeInset)
                .frame(width: wingWidth, height: bandHeight, alignment: .leading)

            Color.clear
                .frame(width: CGFloat(geometry.notchWidth), height: bandHeight)
                .accessibilityHidden(true)

            rightWing
                .padding(.leading, 8)
                .padding(.trailing, edgeInset)
                .frame(width: wingWidth, height: bandHeight, alignment: .trailing)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    @ViewBuilder
    private var leftWing: some View {
        switch event.kind {
        case .mediaTrackChanged(let track):
            AsyncDataImage(data: track.artworkData, maxPixelSize: 64) { image in
                NotchArtworkThumbnail(image: image, size: 20, cornerRadius: 6)
            } placeholder: {
                NotchArtworkThumbnail(image: nil, size: 20, cornerRadius: 6)
            }
        case .volumeChanged(let level, let muted):
            symbol(volumeSymbol(level: level, muted: muted), dimmed: muted)
        case .brightnessChanged:
            symbol("sun.max.fill")
        case .powerSourceChanged(let isCharging, _):
            symbol(isCharging ? "bolt.fill" : "battery.100")
        case .batteryLow:
            symbol("battery.25", color: NotchTheme.danger)
        case .bluetoothDevice(_, let connected, _):
            symbol(connected ? "headphones" : "headphones.slash", dimmed: !connected)
        case .clipboardGroupStep:
            symbol("doc.on.clipboard", color: FeatureID.clipboard.tint)
        }
    }

    @ViewBuilder
    private var rightWing: some View {
        switch event.kind {
        case .mediaTrackChanged(let track):
            twoLineText(track.title, track.artist.isEmpty ? track.sourceName : track.artist)
        case .volumeChanged(let level, let muted):
            levelReadout(level: muted ? 0 : level, dimmed: muted)
        case .brightnessChanged(let level):
            levelReadout(level: level)
        case .powerSourceChanged(let isCharging, let percentage):
            twoLineText(
                percentage.map(percentText) ?? "--",
                isCharging ? L10n.text(.charging) : L10n.text(.onBattery),
                numeric: true
            )
        case .batteryLow(let percentage):
            valueText(percentText(percentage), color: NotchTheme.danger)
        case .bluetoothDevice(_, let connected, let batteryLevel):
            if let batteryLevel {
                valueText(percentText(batteryLevel))
            } else {
                Text(connected ? L10n.text(.connected) : L10n.text(.disconnected))
                    .font(.notchControl)
                    .foregroundStyle(connected ? NotchTheme.textPrimary : NotchTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        case .clipboardGroupStep(let step):
            twoLineText(
                step.text,
                // The count first, so a long name does not push it out.
                step.groupName.map { "\(step.position)/\(step.count) \($0)" }
                    ?? L10n.text(.clipboardGroupCopiedStep, step.position, step.count)
            )
        }
    }

    // MARK: Pieces

    private func symbol(_ name: String, color: Color = NotchTheme.textPrimary, dimmed: Bool = false) -> some View {
        Image(systemName: name)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(dimmed ? NotchTheme.textTertiary : color)
            .frame(width: 20, height: 20)
            .contentTransition(.symbolEffect(.replace))
    }

    private func levelReadout(level: Double, dimmed: Bool = false) -> some View {
        HStack(spacing: 8) {
            NotchLevelBar(
                value: level,
                tint: dimmed ? NotchTheme.textTertiary : NotchTheme.textPrimary,
                animation: NotchMotion.animation(.hoverReveal)
            )

            valueText("\(Int((min(1, max(0, level)) * 100).rounded()))")
                .frame(width: 22, alignment: .trailing)
        }
    }

    private func valueText(_ text: String, color: Color = NotchTheme.textPrimary) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold).monospacedDigit())
            .foregroundStyle(color)
            .lineLimit(1)
            .contentTransition(.numericText())
    }

    private func twoLineText(_ title: String, _ detail: String, numeric: Bool = false) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(title)
                .font(numeric ? .system(size: 12, weight: .semibold).monospacedDigit() : .system(size: 11, weight: .semibold))
                .foregroundStyle(NotchTheme.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)

            Text(detail)
                .font(.system(size: 10, weight: .regular))
                .foregroundStyle(NotchTheme.textSecondary)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private func volumeSymbol(level: Double, muted: Bool) -> String {
        if muted || level <= 0.01 {
            return "speaker.slash.fill"
        } else if level < 0.34 {
            return "speaker.wave.1.fill"
        } else if level < 0.68 {
            return "speaker.wave.2.fill"
        } else {
            return "speaker.wave.3.fill"
        }
    }

    private func percentText(_ value: Double) -> String {
        "\(Int((min(1, max(0, value)) * 100).rounded()))%"
    }

    private var bandHeight: CGFloat {
        geometry.hasNotch ? CGFloat(geometry.notchHeight) : 34
    }

    private var edgeInset: CGFloat { 10 }
}
