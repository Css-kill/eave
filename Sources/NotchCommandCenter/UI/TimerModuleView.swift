import NotchCommandCenterCore
import SwiftUI

/// Three columns over a full-width minute slider: when it ends on the left,
/// the time in the middle, the buttons on the right. Setting and counting
/// down share the layout: before starting the slider picks the length; while
/// running it is the time left and dragging it changes that.
struct TimerModuleView: View {
    let model: AppModel
    @State private var draft = TimerDraft()
    @Environment(\.notchStage) private var stage

    private let tint = FeatureID.timer.tint

    private var isRunning: Bool {
        model.timer.isRunning
    }

    private var isPaused: Bool {
        model.timer.isPaused
    }

    var body: some View {
        VStack(spacing: CGFloat(TimerModuleLayout.rowSpacing)) {
            // Equal flexible side columns keep the numeral truly centred.
            HStack(alignment: .center, spacing: 12) {
                endTime
                    .frame(maxWidth: .infinity, alignment: .leading)
                numeral
                actions
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }

            TimerRulerView(
                value: rulerValue,
                tint: tint,
                isDimmed: isPaused,
                onSet: setMinutes,
                onStep: stepMinutes
            )
            .frame(height: CGFloat(TimerModuleLayout.rulerHeight))
            .help(L10n.text(.timerDragHint))
        }
        .padding(.horizontal, NotchTheme.contentInset + 4)
        .padding(.bottom, NotchTheme.contentBottomInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .animation(NotchMotion.animation(.surfaceResize), value: isRunning)
        .animation(NotchMotion.animation(.hoverReveal), value: isPaused)
    }

    // MARK: Readouts

    /// The numeral takes the height left over by the ruler; on a short
    /// panel the unit moves beside it.
    private var readout: TimerModuleLayout.Readout {
        TimerModuleLayout.readout(contentHeight: Double(stage.contentHeight))
    }

    @ViewBuilder
    private var numeral: some View {
        if readout.unitInline {
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                numeralText
                unitText
            }
            .accessibilityElement(children: .combine)
        } else {
            VStack(spacing: 0) {
                numeralText
                unitText
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var numeralText: some View {
            Text(isRunning ? Formatters.duration(model.timer.remainingSeconds) : "\(draft.minutes)")
                .font(.notchNumeral(CGFloat(readout.numeralSize)))
                .foregroundStyle(isPaused ? NotchTheme.textSecondary : NotchTheme.textPrimary)
                .contentTransition(.numericText(countsDown: isRunning))
                .animation(NotchMotion.animation(.dataUpdate), value: draft.minutes)
                .lineLimit(1)
                .fixedSize()
    }

    private var unitText: some View {
            Text(unitLabel)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isPaused ? tint : NotchTheme.textSecondary)
                .lineLimit(1)
                .fixedSize()
    }

    private var unitLabel: String {
        if isPaused { return L10n.text(.timerPaused) }
        return L10n.text(isRunning ? .timerRemaining : .timerMinuteUnit)
    }

    private var endTime: some View {
        TimelineView(.everyMinute) { context in
            VStack(alignment: .leading, spacing: 0) {
                Text(L10n.text(.timerEndsLabel))
                    .font(.notchCaption)
                    .foregroundStyle(NotchTheme.textSecondary)
                Text(isPaused ? "--:--" : Formatters.eventTime(context.date.addingTimeInterval(secondsLeft)))
                    .font(.notchNumeral(min(28, max(20, CGFloat(readout.numeralSize) * 0.4))))
                    .foregroundStyle(isPaused ? NotchTheme.textTertiary : tint)
                    .contentTransition(.numericText())
                    .lineLimit(1)
            }
            .fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    private var secondsLeft: TimeInterval {
        isRunning ? TimeInterval(model.timer.remainingSeconds) : draft.duration
    }

    // MARK: Actions

    @ViewBuilder
    private var actions: some View {
        let primary = CGFloat(TimerModuleLayout.primaryButtonSize)
        let secondary = CGFloat(TimerModuleLayout.secondaryButtonSize)

        if isRunning {
            HStack(spacing: 8) {
                Button {
                    withAnimation(NotchMotion.animation(.dataUpdate)) {
                        model.addTimerTime(minutes: 5)
                    }
                } label: {
                    Text("+5")
                        .font(.system(size: 14, weight: .semibold).monospacedDigit())
                        .foregroundStyle(NotchTheme.textPrimary)
                        .frame(width: secondary, height: secondary)
                        .background(NotchTheme.fillHover, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(NotchPressStyle())
                .help("+" + L10n.text(.timerMinutes, 5))
                .accessibilityLabel(Text("+" + L10n.text(.timerMinutes, 5)))

                roundButton(
                    symbol: isPaused ? "play.fill" : "pause.fill",
                    label: L10n.text(isPaused ? .timerResume : .timerPause),
                    size: secondary,
                    foreground: .black,
                    background: isPaused ? tint : .white
                ) {
                    model.toggleTimerPause()
                }

                roundButton(
                    symbol: "stop.fill",
                    label: L10n.text(.stop),
                    size: secondary,
                    foreground: NotchTheme.textPrimary,
                    background: NotchTheme.fillHover
                ) {
                    withAnimation(NotchMotion.animation(.surfaceResize)) {
                        model.cancelTimer()
                    }
                }
            }
            .transition(.scale(scale: 0.85).combined(with: .opacity))
        } else {
            roundButton(
                symbol: "play.fill",
                label: L10n.text(.start),
                size: primary,
                foreground: .black,
                background: tint
            ) {
                withAnimation(NotchMotion.animation(.surfaceResize)) {
                    model.startTimer(duration: draft.duration)
                }
            }
            .transition(.scale(scale: 0.85).combined(with: .opacity))
        }
    }

    private func roundButton(
        symbol: String,
        label: String,
        size: CGFloat,
        foreground: Color,
        background: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.32, weight: .bold))
                .foregroundStyle(foreground)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: size, height: size)
                .background(background, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(NotchPressStyle())
        .help(label)
        .accessibilityLabel(Text(label))
    }

    // MARK: Ruler

    private var rulerValue: Double {
        isRunning ? Double(model.timer.remainingSeconds) / 60 : Double(draft.minutes)
    }

    private func setMinutes(_ minutes: Int, animated: Bool) {
        let apply = {
            if isRunning {
                model.setTimerRemaining(minutes: max(1, minutes))
            } else {
                draft.selectPreset(minutes: minutes)
            }
        }
        if animated {
            withAnimation(NotchMotion.animation(.dataUpdate), apply)
        } else {
            apply()
        }
    }

    private func stepMinutes(_ delta: Int) {
        if isRunning {
            let current = Int((Double(model.timer.remainingSeconds) / 60).rounded())
            model.setTimerRemaining(minutes: max(1, current + delta))
        } else {
            draft.adjust(by: delta)
        }
    }
}
