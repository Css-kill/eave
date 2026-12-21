import Foundation

public struct PickedColor: Codable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = Self.clamp(red)
        self.green = Self.clamp(green)
        self.blue = Self.clamp(blue)
    }

    public init?(hex: String) {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") {
            value.removeFirst()
        }
        guard value.count == 6, let integer = UInt32(value, radix: 16) else {
            return nil
        }
        self.init(
            red: Double((integer >> 16) & 0xff) / 255,
            green: Double((integer >> 8) & 0xff) / 255,
            blue: Double(integer & 0xff) / 255
        )
    }

    public var hex: String {
        String(format: "#%02X%02X%02X", redByte, greenByte, blueByte)
    }

    private var redByte: Int { Self.byte(red) }
    private var greenByte: Int { Self.byte(green) }
    private var blueByte: Int { Self.byte(blue) }

    private static func clamp(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(1, max(0, value))
    }

    private static func byte(_ value: Double) -> Int {
        Int((clamp(value) * 255).rounded())
    }
}

extension PickedColor: Equatable {
    public static func == (lhs: PickedColor, rhs: PickedColor) -> Bool {
        lhs.redByte == rhs.redByte && lhs.greenByte == rhs.greenByte && lhs.blueByte == rhs.blueByte
    }
}

extension PickedColor: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(redByte)
        hasher.combine(greenByte)
        hasher.combine(blueByte)
    }
}

public struct ColorHistory: Codable, Equatable, Sendable {
    public var colors: [PickedColor]
    public var limit: Int

    public init(colors: [PickedColor] = [], limit: Int = 12) {
        self.limit = max(1, limit)
        self.colors = Array(colors.prefix(self.limit))
    }

    public mutating func record(_ color: PickedColor) {
        colors.removeAll { $0 == color }
        colors.insert(color, at: 0)
        if colors.count > limit {
            colors.removeLast(colors.count - limit)
        }
    }
}
