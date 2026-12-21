import NotchCommandCenterCore
import XCTest

final class AccentColorTests: XCTestCase {
    func testInitClampsComponents() {
        let color = AccentColor(red: -0.5, green: 1.5, blue: 0.5)
        XCTAssertEqual(color.red, 0)
        XCTAssertEqual(color.green, 1)
        XCTAssertEqual(color.blue, 0.5)
    }

    func testVividKeepsHueOfSaturatedColor() {
        let vividRed = AccentColor(red: 0.8, green: 0.1, blue: 0.1).vividForDarkBackground()
        XCTAssertGreaterThan(vividRed.red, vividRed.green)
        XCTAssertGreaterThan(vividRed.red, vividRed.blue)
        XCTAssertGreaterThanOrEqual(max(vividRed.red, vividRed.green, vividRed.blue), 0.66)
    }

    func testVividBrightensDarkColor() {
        let dark = AccentColor(red: 0.10, green: 0.05, blue: 0.20).vividForDarkBackground()
        XCTAssertGreaterThanOrEqual(max(dark.red, dark.green, dark.blue), 0.66)
    }

    func testVividLeavesGrayscaleUnsaturated() {
        let gray = AccentColor(red: 0.5, green: 0.5, blue: 0.5).vividForDarkBackground()
        let (_, saturation, _) = AccentColor.hsb(red: gray.red, green: gray.green, blue: gray.blue)
        XCTAssertLessThan(saturation, 0.1)
    }

    func testFromPixelsPrefersVividRegionOverGrayBackground() {
        var pixels: [(red: Double, green: Double, blue: Double)] = Array(
            repeating: (red: 0.2, green: 0.2, blue: 0.2),
            count: 40
        )
        pixels.append(contentsOf: Array(repeating: (red: 0.1, green: 0.3, blue: 0.9), count: 4))

        let accent = AccentColor.fromPixels(pixels)
        XCTAssertNotNil(accent)
        guard let accent else { return }
        XCTAssertGreaterThan(accent.blue, accent.red)
        XCTAssertGreaterThan(accent.blue, accent.green)
    }

    func testFromPixelsFallsBackToPlainAverageForGrayArtwork() {
        let pixels = Array(repeating: (red: 0.45, green: 0.45, blue: 0.45), count: 16)
        let accent = AccentColor.fromPixels(pixels)
        XCTAssertNotNil(accent)
        guard let accent else { return }
        let (_, saturation, brightness) = AccentColor.hsb(red: accent.red, green: accent.green, blue: accent.blue)
        XCTAssertLessThan(saturation, 0.1)
        XCTAssertGreaterThanOrEqual(brightness, 0.66)
    }

    func testFromPixelsEmptyReturnsNil() {
        XCTAssertNil(AccentColor.fromPixels([]))
    }

    func testHSBRoundTrip() {
        let (h, s, b) = AccentColor.hsb(red: 0.2, green: 0.7, blue: 0.4)
        let (r, g, bl) = AccentColor.rgb(hue: h, saturation: s, brightness: b)
        XCTAssertEqual(r, 0.2, accuracy: 0.01)
        XCTAssertEqual(g, 0.7, accuracy: 0.01)
        XCTAssertEqual(bl, 0.4, accuracy: 0.01)
    }
}
