public enum TimerModuleLayout {
    /// Scales the slider can show, smallest first. It uses the smallest one
    /// that leaves room above the value, so 25 minutes sits on a 60 scale.
    public static let rulerScales = [60, 120, 180]
    /// The value must stay this far below a scale's end to keep that scale,
    /// so the knob is never pinned against the right edge.
    public static let rulerHeadroom = 5
    public static let rulerHeight: Double = 44
    /// Room on each side so the knob is not clipped at 0 or the end.
    public static let rulerInset: Double = 9
    public static let numeralSize: Double = 56
    public static let primaryButtonSize: Double = 50
    public static let secondaryButtonSize: Double = 40
    public static let rowSpacing: Double = 8

    public static var rulerMaxMinutes: Int { TimerDraft.maximumMinutes }

    public static var requiredContentHeight: Double {
        // The numeral's line box is about 1.2x its point size, plus its caption.
        numeralSize * 1.2 + 14 + rowSpacing + rulerHeight
    }

    /// The scale for a value: the smallest that keeps it clear of the end.
    public static func rulerScale(for minutes: Double) -> Int {
        rulerScales.first { minutes <= Double($0 - rulerHeadroom) } ?? rulerScales.last ?? rulerMaxMinutes
    }

    /// Minutes between ticks, and between labelled ticks, on a scale.
    public static func rulerSteps(scale: Int) -> (minor: Int, major: Int) {
        switch scale {
        case ...60: (1, 10)
        case ...120: (2, 20)
        default: (5, 30)
        }
    }

    /// Whole minutes for a point `x` along a slider `width` wide.
    public static func rulerMinutes(atX x: Double, width: Double, scale: Int) -> Int {
        let usable = max(1, width - rulerInset * 2)
        let fraction = min(1, max(0, (x - rulerInset) / usable))
        return max(1, Int((fraction * Double(scale)).rounded()))
    }

    /// Where `minutes` sits along a slider `width` wide.
    public static func rulerX(for minutes: Double, width: Double, scale: Int) -> Double {
        let usable = max(1, width - rulerInset * 2)
        let fraction = min(1, max(0, minutes / Double(max(1, scale))))
        return rulerInset + usable * fraction
    }
}
