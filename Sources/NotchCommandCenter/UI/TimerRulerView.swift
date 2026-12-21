import AppKit
import NotchCommandCenterCore
import SwiftUI

/// A minute slider spanning the full width: a track lit from 0 up to the
/// value, ticks above it, labels below and a knob at the value. Its scale is
/// 0–60 minutes and widens to 120 or 180 for longer times. Drag or click to
/// set it; scroll or swipe to nudge it a minute at a time. While a countdown
/// runs, the lit part is the time left.
struct TimerRulerView: View, @preconcurrency Animatable {
    /// Minutes at the knob.
    var value: Double
    let tint: Color
    var isDimmed = false
    /// Sets the value to whole minutes, from a drag or a click.
    let onSet: (_ minutes: Int, _ animated: Bool) -> Void
    /// Moves the value by whole minutes, from the scroll wheel or VoiceOver.
    let onStep: (_ minutes: Int) -> Void

    /// Held while dragging so the scale does not change under the pointer.
    @State private var lockedScale: Int?
    @State private var lastHapticMinute: Int?
    @State private var scroll = RulerScrollMonitor()

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    private static let trackY: CGFloat = 22
    private static let trackHeight: CGFloat = 5
    private static let knobSize: CGFloat = 16
    private static let warm = Color(red: 1.0, green: 0.84, blue: 0.04)

    private var scale: Int {
        lockedScale ?? TimerModuleLayout.rulerScale(for: value)
    }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let knobX = CGFloat(TimerModuleLayout.rulerX(for: value, width: Double(width), scale: scale))

            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    draw(in: &context, size: size, knobX: knobX)
                }

                Circle()
                    .fill(Color.white)
                    .frame(width: Self.knobSize, height: Self.knobSize)
                    .shadow(color: isDimmed ? .black.opacity(0.4) : tint.opacity(0.9), radius: isDimmed ? 2 : 7)
                    .position(x: knobX, y: Self.trackY + Self.trackHeight / 2)
                    .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .gesture(dragGesture(width: width))
        }
        .onHover { inside in
            if inside {
                scroll.start(pointsPerMinute: 8, handler: onStep)
            } else {
                scroll.stop()
            }
        }
        .onDisappear { scroll.stop() }
        .accessibilityElement()
        .accessibilityLabel(Text(L10n.text(.timerDuration)))
        .accessibilityValue(Text(L10n.text(.timerMinutes, Int(value.rounded()))))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onStep(1)
            case .decrement: onStep(-1)
            @unknown default: break
            }
        }
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, knobX: CGFloat) {
        let inset = CGFloat(TimerModuleLayout.rulerInset)
        let width = Double(size.width)
        let steps = TimerModuleLayout.rulerSteps(scale: scale)
        let lit = isDimmed ? Color.white.opacity(0.5) : tint

        // Track, then the lit part from 0 to the knob.
        let track = CGRect(x: inset, y: Self.trackY, width: size.width - inset * 2, height: Self.trackHeight)
        context.fill(Path(roundedRect: track, cornerRadius: Self.trackHeight / 2), with: .color(.white.opacity(0.12)))
        let filled = CGRect(x: inset, y: Self.trackY, width: max(0, knobX - inset), height: Self.trackHeight)
        if filled.width > 0 {
            let shading: GraphicsContext.Shading = isDimmed
                ? .color(lit)
                : .linearGradient(
                    Gradient(colors: [tint.opacity(0.85), Self.warm]),
                    startPoint: CGPoint(x: filled.minX, y: 0),
                    endPoint: CGPoint(x: max(filled.maxX, filled.minX + 1), y: 0)
                )
            context.fill(Path(roundedRect: filled, cornerRadius: Self.trackHeight / 2), with: shading)
        }

        // Ticks above the track, labels below on the major ones.
        for minute in stride(from: 0, through: scale, by: steps.minor) {
            let x = CGFloat(TimerModuleLayout.rulerX(for: Double(minute), width: width, scale: scale))
            let isMajor = minute % steps.major == 0
            let isLit = Double(minute) <= value + 0.001
            let height: CGFloat = isMajor ? 8 : 4
            let rect = CGRect(x: x - 0.75, y: Self.trackY - 4 - height, width: 1.5, height: height)
            let color = isLit ? lit.opacity(isMajor ? 0.95 : 0.6) : Color.white.opacity(isMajor ? 0.4 : 0.18)
            context.fill(Path(roundedRect: rect, cornerRadius: 0.75), with: .color(color))

            if isMajor {
                let label = Text("\(minute)")
                    .font(.system(size: 10, weight: .medium).monospacedDigit())
                    .foregroundColor(isLit ? lit.opacity(0.9) : Color.white.opacity(0.42))
                context.draw(label, at: CGPoint(x: x, y: Self.trackY + Self.trackHeight + 11))
            }
        }
    }

    private func dragGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { drag in
                let isFirst = lockedScale == nil
                if isFirst { lockedScale = scale }
                let minutes = TimerModuleLayout.rulerMinutes(
                    atX: Double(drag.location.x),
                    width: Double(width),
                    scale: lockedScale ?? scale
                )
                tick(minutes)
                // The press itself jumps there smoothly; the drag follows.
                onSet(minutes, isFirst)
            }
            .onEnded { _ in
                lockedScale = nil
                lastHapticMinute = nil
            }
    }

    private func tick(_ minute: Int) {
        guard minute != lastHapticMinute else { return }
        if lastHapticMinute != nil {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
        lastHapticMinute = minute
    }
}

/// Turns scroll-wheel and trackpad swipes over the ruler into whole minutes.
/// A local monitor is used because the ruler is drawn, not a scroll view.
@MainActor
private final class RulerScrollMonitor {
    private var monitor: Any?
    private var pending: Double = 0

    func start(pointsPerMinute: Double, handler: @escaping (Int) -> Void) {
        stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self else { return event }
            let horizontal = abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY)
            // Swiping the tape left brings larger minutes under the line.
            let delta = horizontal ? -event.scrollingDeltaX : event.scrollingDeltaY
            if event.hasPreciseScrollingDeltas {
                pending += Double(delta) / pointsPerMinute
            } else {
                pending += delta > 0 ? 1 : (delta < 0 ? -1 : 0)
            }
            let whole = Int(pending.rounded(.towardZero))
            if whole != 0 {
                pending -= Double(whole)
                handler(whole)
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }
            return nil
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
        pending = 0
    }
}
