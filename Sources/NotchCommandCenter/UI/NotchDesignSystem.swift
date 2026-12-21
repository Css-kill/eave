import NotchCommandCenterCore
import SwiftUI

enum L10n {
    static func text(_ key: ProductTextKey) -> String {
        ProductText.text(key)
    }

    static func text(_ key: ProductTextKey, _ arguments: CVarArg...) -> String {
        String(format: ProductText.text(key), arguments: arguments)
    }
}

extension AccentColor {
    var swiftUIColor: Color {
        Color(red: red, green: green, blue: blue)
    }
}

extension MediaFeature {
    /// Colour in the interface comes from content: the artwork's accent
    /// when there is one, plain white otherwise.
    var accentColor: Color {
        accent?.swiftUIColor ?? NotchTheme.textPrimary
    }
}

// MARK: - Tokens

/// The notch surface is pure black so it fuses with the hardware. Hierarchy
/// comes from white alpha steps; colour is reserved for content (artwork,
/// calendars) and for values that need attention.
enum NotchTheme {
    static let textPrimary = Color.white.opacity(0.92)
    static let textSecondary = Color.white.opacity(0.64)
    static let textTertiary = Color.white.opacity(0.50)
    static let textDisabled = Color.white.opacity(0.30)

    static let fill = Color.white.opacity(0.06)
    static let fillHover = Color.white.opacity(0.10)
    static let fillSelected = Color.white.opacity(0.16)
    static let hairline = Color.white.opacity(0.10)

    static let warning = Color(red: 1.0, green: 0.70, blue: 0.25)
    static let danger = Color(red: 1.0, green: 0.44, blue: 0.40)

    static let rowRadius: CGFloat = 8
    static let cardRadius: CGFloat = 12
    static let artworkRadius: CGFloat = 16
    static let shellRadius: CGFloat = 24

    /// Horizontal inset shared by every module's content.
    static let contentInset: CGFloat = 16
    /// Space left under module content inside the content stage.
    static let contentBottomInset: CGFloat = 14
}

extension Font {
    /// Condensed tabular numerals: the surface's one typographic signature.
    static func notchNumeral(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold).width(.condensed).monospacedDigit()
    }

    static let notchTitle = Font.system(size: 15, weight: .semibold)
    static let notchBody = Font.system(size: 13, weight: .medium)
    static let notchControl = Font.system(size: 12, weight: .medium)
    static let notchCaption = Font.system(size: 11, weight: .regular)
    static let notchCaptionDigits = Font.system(size: 11, weight: .regular).monospacedDigit()
}

// MARK: - Controls

enum NotchIconButtonStyle {
    /// No resting background; a fill appears on hover.
    case ghost
    /// A resting fill, used for stepper-like controls.
    case filled
    /// White disc with a black glyph: the one primary control of a view.
    case solid
}

struct NotchIconButton: View {
    let symbol: String
    let accessibilityLabel: String
    var help: String?
    var size: CGFloat = 24
    var symbolSize: CGFloat = 12
    var style: NotchIconButtonStyle = .ghost
    var tint: Color = NotchTheme.textSecondary
    var cornerRadius: CGFloat?
    var action: () -> Void
    @State private var isHovered = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: symbolSize, weight: .semibold))
                .foregroundStyle(foreground)
                .frame(width: size, height: size)
                .background(background, in: shape)
                .contentShape(shape)
        }
        .buttonStyle(NotchPressStyle())
        .help(help ?? accessibilityLabel)
        .accessibilityLabel(Text(accessibilityLabel))
        .onHover { isHovered = $0 }
        .animation(NotchMotion.animation(.hoverReveal), value: isHovered)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius ?? size / 2, style: .continuous)
    }

    private var foreground: Color {
        guard isEnabled else { return NotchTheme.textDisabled }
        switch style {
        case .solid:
            return .black
        case .ghost, .filled:
            return isHovered ? NotchTheme.textPrimary : tint
        }
    }

    private var background: Color {
        switch style {
        case .solid:
            guard isEnabled else { return NotchTheme.fillHover }
            return .white.opacity(isHovered ? 1 : 0.94)
        case .filled:
            return isHovered ? NotchTheme.fillSelected : NotchTheme.fillHover
        case .ghost:
            return isHovered && isEnabled ? NotchTheme.fillHover : .clear
        }
    }
}

/// Shared press feedback: a small scale-down, no bounce.
struct NotchPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !NotchMotion.reduceMotion ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.86 : 1)
            .animation(NotchMotion.animation(.hoverReveal), value: configuration.isPressed)
    }
}

enum NotchPillRole {
    case primary
    case secondary
    case destructive
}

/// Capsule button. One `.primary` per view at most.
struct NotchPillButtonStyle: ButtonStyle {
    var role: NotchPillRole = .secondary
    var height: CGFloat = 28
    var isSelected = false

    func makeBody(configuration: Configuration) -> some View {
        PillBody(configuration: configuration, role: role, height: height, isSelected: isSelected)
    }

    private struct PillBody: View {
        let configuration: Configuration
        let role: NotchPillRole
        let height: CGFloat
        let isSelected: Bool
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .font(role == .primary ? .system(size: 12, weight: .semibold) : .notchControl)
                .foregroundStyle(foreground)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(height: height)
                .background(background, in: Capsule(style: .continuous))
                .contentShape(Capsule(style: .continuous))
                .scaleEffect(configuration.isPressed && !NotchMotion.reduceMotion ? 0.97 : 1)
                .onHover { isHovered = $0 }
                .animation(NotchMotion.animation(.hoverReveal), value: isHovered)
                .animation(NotchMotion.animation(.hoverReveal), value: configuration.isPressed)
        }

        private var foreground: Color {
            switch role {
            case .primary:
                return .black
            case .secondary:
                return isSelected || isHovered ? NotchTheme.textPrimary : NotchTheme.textSecondary
            case .destructive:
                return NotchTheme.danger
            }
        }

        private var background: Color {
            switch role {
            case .primary:
                return .white.opacity(configuration.isPressed ? 0.80 : (isHovered ? 1 : 0.94))
            case .secondary:
                if isSelected || configuration.isPressed { return NotchTheme.fillSelected }
                return isHovered ? NotchTheme.fillHover : NotchTheme.fill
            case .destructive:
                return NotchTheme.danger.opacity(configuration.isPressed ? 0.28 : (isHovered ? 0.22 : 0.16))
            }
        }
    }
}

/// Thin track with a fill. Used for media progress, volume, the timer and the
/// HUD so every level in the surface reads the same way.
struct NotchLevelBar: View {
    var value: Double
    var tint: Color = NotchTheme.textPrimary
    var restingHeight: CGFloat = 4
    var activeHeight: CGFloat = 6
    var animation: Animation? = nil
    /// Called with a 0...1 fraction while dragging; nil makes the bar read-only.
    var onChange: ((Double) -> Void)? = nil
    var onEnded: ((Double) -> Void)? = nil
    /// Told when a drag on the bar starts and stops, so surrounding gestures
    /// can stand aside.
    var onDragStateChange: ((Bool) -> Void)? = nil
    @State private var isHovered = false
    @State private var isDragging = false

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(NotchTheme.fillSelected)
                Capsule(style: .continuous)
                    .fill(tint)
                    .frame(width: fillWidth(in: proxy.size.width))
                    .animation(isDragging ? nil : animation, value: value)
            }
            .frame(height: isActive ? activeHeight : restingHeight)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(dragGesture(width: proxy.size.width), including: onChange == nil ? .none : .all)
        }
        .frame(height: max(activeHeight, 14))
        .onHover { isHovered = $0 }
        .animation(NotchMotion.animation(.hoverReveal), value: isActive)
    }

    private var isActive: Bool {
        onChange != nil && (isHovered || isDragging)
    }

    private func fillWidth(in width: CGFloat) -> CGFloat {
        let clamped = CGFloat(min(1, max(0, value)))
        return clamped <= 0 ? 0 : max(restingHeight, width * clamped)
    }

    private func dragGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard width > 0 else { return }
                if !isDragging { onDragStateChange?(true) }
                isDragging = true
                onChange?(fraction(value.location.x, width: width))
            }
            .onEnded { value in
                isDragging = false
                onDragStateChange?(false)
                guard width > 0 else { return }
                onEnded?(fraction(value.location.x, width: width))
            }
    }

    private func fraction(_ x: CGFloat, width: CGFloat) -> Double {
        Double(min(1, max(0, x / width)))
    }
}

/// Small caption that heads a module's content.
struct NotchSectionLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.notchCaption)
            .foregroundStyle(NotchTheme.textSecondary)
            .lineLimit(1)
    }
}

struct NotchEmptyState: View {
    let symbol: String
    let title: String
    var message: String? = nil
    var buttonTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(NotchTheme.textTertiary)
                .padding(.bottom, 2)

            Text(title)
                .font(.notchBody)
                .foregroundStyle(NotchTheme.textPrimary)
                .lineLimit(1)

            if let message {
                Text(message)
                    .font(.notchCaption)
                    .foregroundStyle(NotchTheme.textSecondary)
                    .lineLimit(1)
            }

            if let buttonTitle, let action {
                Button(buttonTitle, action: action)
                    .buttonStyle(NotchPillButtonStyle(role: .primary, height: 26))
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}

struct NotchSmallButtonStyle: ButtonStyle {
    var tint: Color = NotchTheme.textPrimary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.notchControl)
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(
                configuration.isPressed ? NotchTheme.fillSelected : NotchTheme.fillHover,
                in: Capsule(style: .continuous)
            )
    }
}

/// A plain text action for places where a filled button would be too loud.
struct NotchTextButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        TextBody(configuration: configuration)
    }

    private struct TextBody: View {
        let configuration: Configuration
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .font(.notchCaption)
                .foregroundStyle(isHovered || configuration.isPressed ? NotchTheme.textPrimary : NotchTheme.textSecondary)
                .contentShape(Rectangle())
                .onHover { isHovered = $0 }
                .animation(NotchMotion.animation(.hoverReveal), value: isHovered)
        }
    }
}
