import AppKit
import NotchCommandCenterCore
import SwiftUI

struct ColorPickerModuleView: View {
    let model: AppModel
    /// A colour picked from the history; nil shows the most recent one.
    @State private var selection: PickedColor?
    @State private var copiedHex: String?
    @Environment(\.notchStage) private var stage

    private var currentSwatchSize: CGFloat {
        CGFloat(ColorPickerModuleLayout.currentSwatchSize(contentHeight: Double(stage.contentHeight)))
    }

    private var historySwatchHeight: CGFloat {
        CGFloat(ColorPickerModuleLayout.historySwatchHeight(contentHeight: Double(stage.contentHeight)))
    }

    private var colors: [PickedColor] {
        model.colorPicker.history.colors
    }

    private var current: PickedColor? {
        if let selection, colors.contains(selection) {
            return selection
        }
        return colors.first
    }

    var body: some View {
        Group {
            if let current {
                HStack(alignment: .top, spacing: 16) {
                    detail(current)
                        .frame(width: currentSwatchSize + 12 + 132, alignment: .leading)

                    Rectangle()
                        .fill(NotchTheme.hairline)
                        .frame(width: 1)

                    history
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            } else {
                NotchEmptyState(
                    symbol: "eyedropper",
                    title: L10n.text(.emptyColorsTitle),
                    buttonTitle: L10n.text(.pickColor)
                ) {
                    pickColor()
                }
            }
        }
        .padding(.horizontal, NotchTheme.contentInset)
        .padding(.bottom, NotchTheme.contentBottomInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: Current colour

    private func detail(_ color: PickedColor) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                swatch(color, cornerRadius: NotchTheme.artworkRadius)
                    .frame(width: currentSwatchSize, height: currentSwatchSize)

                VStack(alignment: .leading, spacing: 2) {
                    Text(color.hex)
                        .font(.notchNumeral(24))
                        .foregroundStyle(NotchTheme.textPrimary)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.top, -3)
                        .padding(.bottom, 2)

                    Text(rgbLabel(color))
                    Text(hslLabel(color))
                }
                .font(.notchCaptionDigits)
                .foregroundStyle(NotchTheme.textSecondary)
                .lineLimit(1)
            }

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                Button(L10n.text(.pickColor)) {
                    pickColor()
                }
                .buttonStyle(NotchPillButtonStyle(role: .primary))

                Button(copiedHex == color.hex ? L10n.text(.clipboardCopied) : L10n.text(.colorCopyHex)) {
                    copy(color)
                }
                .buttonStyle(NotchPillButtonStyle())
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    // MARK: History

    private var history: some View {
        VStack(alignment: .leading, spacing: CGFloat(ColorPickerModuleLayout.gridSpacing)) {
            NotchSectionLabel(text: L10n.text(.colorRecent))
                .frame(height: CGFloat(ColorPickerModuleLayout.sectionLabelHeight))

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4),
                alignment: .leading,
                spacing: CGFloat(ColorPickerModuleLayout.gridSpacing)
            ) {
                ForEach(colors.prefix(8), id: \.self) { color in
                    Button {
                        selection = color
                        copy(color)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            swatch(color, cornerRadius: NotchTheme.rowRadius)
                                .frame(height: historySwatchHeight)

                            Text(color.hex)
                                .font(.notchCaptionDigits)
                                .foregroundStyle(color == current ? NotchTheme.textPrimary : NotchTheme.textSecondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(NotchPressStyle())
                    .help("\(L10n.text(.copy)) \(color.hex)")
                }
            }
        }
    }

    private func swatch(_ color: PickedColor, cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return shape
            .fill(Color(red: color.red, green: color.green, blue: color.blue))
            // Keeps near-black colours visible against the surface.
            .overlay(shape.strokeBorder(NotchTheme.hairline, lineWidth: 1))
    }

    // MARK: Actions

    private func copy(_ color: PickedColor) {
        model.colorPicker.copy(color)
        let hex = color.hex
        copiedHex = hex
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            guard copiedHex == hex else { return }
            copiedHex = nil
        }
    }

    private func pickColor() {
        NSColorSampler().show { color in
            guard let color = color?.usingColorSpace(.sRGB) else { return }
            let picked = PickedColor(red: color.redComponent, green: color.greenComponent, blue: color.blueComponent)
            Task { @MainActor in
                selection = nil
                model.colorPicker.record(picked)
            }
        }
    }

    // MARK: Values

    private func rgbLabel(_ color: PickedColor) -> String {
        let components = [color.red, color.green, color.blue].map { Int(($0 * 255).rounded()) }
        return "RGB \(components[0]) \(components[1]) \(components[2])"
    }

    private func hslLabel(_ color: PickedColor) -> String {
        let maxValue = max(color.red, color.green, color.blue)
        let minValue = min(color.red, color.green, color.blue)
        let delta = maxValue - minValue
        let lightness = (maxValue + minValue) / 2

        var hue = 0.0
        var saturation = 0.0
        if delta > 0 {
            saturation = delta / (1 - abs(2 * lightness - 1))
            switch maxValue {
            case color.red:
                hue = ((color.green - color.blue) / delta).truncatingRemainder(dividingBy: 6)
            case color.green:
                hue = (color.blue - color.red) / delta + 2
            default:
                hue = (color.red - color.green) / delta + 4
            }
            hue *= 60
            if hue < 0 { hue += 360 }
        }

        return "HSL \(Int(hue.rounded()))° \(Int((saturation * 100).rounded()))% \(Int((lightness * 100).rounded()))%"
    }
}
