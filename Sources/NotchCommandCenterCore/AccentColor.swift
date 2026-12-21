import Foundation

/// A display accent derived from album artwork, tuned to read well on the
/// pure-black notch surface.
public struct AccentColor: Equatable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = Self.clamp01(red)
        self.green = Self.clamp01(green)
        self.blue = Self.clamp01(blue)
    }

    public static let fallback = AccentColor(red: 0.34, green: 0.86, blue: 0.74)

    /// Saturation-and-brightness-weighted average of sampled pixels, so one
    /// vivid region wins over large muddy or dark backgrounds.
    public static func fromPixels(_ pixels: [(red: Double, green: Double, blue: Double)]) -> AccentColor? {
        guard !pixels.isEmpty else { return nil }

        var weightedRed = 0.0
        var weightedGreen = 0.0
        var weightedBlue = 0.0
        var totalWeight = 0.0
        var plainRed = 0.0
        var plainGreen = 0.0
        var plainBlue = 0.0

        for pixel in pixels {
            let (_, saturation, brightness) = hsb(red: pixel.red, green: pixel.green, blue: pixel.blue)
            let weight = saturation * saturation * brightness
            weightedRed += pixel.red * weight
            weightedGreen += pixel.green * weight
            weightedBlue += pixel.blue * weight
            totalWeight += weight
            plainRed += pixel.red
            plainGreen += pixel.green
            plainBlue += pixel.blue
        }

        let count = Double(pixels.count)
        let base: AccentColor
        if totalWeight > 0.02 {
            base = AccentColor(
                red: weightedRed / totalWeight,
                green: weightedGreen / totalWeight,
                blue: weightedBlue / totalWeight
            )
        } else {
            base = AccentColor(red: plainRed / count, green: plainGreen / count, blue: plainBlue / count)
        }
        return base.vividForDarkBackground()
    }

    /// Boosts saturation and clamps brightness so the accent glows on black
    /// instead of vanishing (too dark) or blooming to white (too bright).
    public func vividForDarkBackground() -> AccentColor {
        var (hue, saturation, brightness) = Self.hsb(red: red, green: green, blue: blue)

        if saturation > 0.06 {
            saturation = min(1, max(saturation, 0.52))
        }
        brightness = min(0.95, max(brightness, 0.66))

        let (outRed, outGreen, outBlue) = Self.rgb(hue: hue, saturation: saturation, brightness: brightness)
        return AccentColor(red: outRed, green: outGreen, blue: outBlue)
    }

    // MARK: - Color space math

    public static func hsb(red: Double, green: Double, blue: Double) -> (hue: Double, saturation: Double, brightness: Double) {
        let r = clamp01(red)
        let g = clamp01(green)
        let b = clamp01(blue)
        let maxComponent = max(r, g, b)
        let minComponent = min(r, g, b)
        let delta = maxComponent - minComponent

        var hue = 0.0
        if delta > 0 {
            if maxComponent == r {
                hue = ((g - b) / delta).truncatingRemainder(dividingBy: 6)
            } else if maxComponent == g {
                hue = (b - r) / delta + 2
            } else {
                hue = (r - g) / delta + 4
            }
            hue /= 6
            if hue < 0 { hue += 1 }
        }

        let saturation = maxComponent > 0 ? delta / maxComponent : 0
        return (hue, saturation, maxComponent)
    }

    public static func rgb(hue: Double, saturation: Double, brightness: Double) -> (red: Double, green: Double, blue: Double) {
        let h = clamp01(hue) * 6
        let s = clamp01(saturation)
        let v = clamp01(brightness)

        let sector = Int(h.rounded(.down)) % 6
        let fraction = h - h.rounded(.down)
        let p = v * (1 - s)
        let q = v * (1 - s * fraction)
        let t = v * (1 - s * (1 - fraction))

        switch sector {
        case 0: return (v, t, p)
        case 1: return (q, v, p)
        case 2: return (p, v, t)
        case 3: return (p, q, v)
        case 4: return (t, p, v)
        default: return (v, p, q)
        }
    }

    private static func clamp01(_ value: Double) -> Double {
        min(1, max(0, value))
    }
}
