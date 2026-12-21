import Testing
@testable import NotchCommandCenterCore

@Suite("Color history")
struct ColorHistoryTests {
    @Test("converts RGB colors to uppercase hex")
    func convertsRGBColorsToUppercaseHex() {
        let color = PickedColor(red: 0.1, green: 0.5, blue: 1.2)

        #expect(color.hex == "#1A80FF")
        #expect(PickedColor(hex: "#1a80ff") == color)
        #expect(PickedColor(hex: "bad") == nil)
    }

    @Test("history keeps most recent unique colors capped at twelve")
    func historyKeepsMostRecentUniqueColorsCappedAtTwelve() {
        var history = ColorHistory(limit: 12)

        for index in 0..<14 {
            history.record(PickedColor(red: Double(index) / 20, green: 0.1, blue: 0.2))
        }
        let duplicate = history.colors[3]
        history.record(duplicate)

        #expect(history.colors.count == 12)
        #expect(history.colors.first == duplicate)
        #expect(Set(history.colors).count == history.colors.count)
    }
}
