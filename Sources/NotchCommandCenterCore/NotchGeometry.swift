public struct NotchGeometry: Codable, Equatable, Sendable {
    public var hasNotch: Bool
    public var notchWidth: Double
    public var notchHeight: Double

    public init(hasNotch: Bool, notchWidth: Double, notchHeight: Double) {
        self.hasNotch = hasNotch
        self.notchWidth = max(0, notchWidth)
        self.notchHeight = max(0, notchHeight)
    }

    public static var fallback: NotchGeometry {
        NotchGeometry(hasNotch: false, notchWidth: 200, notchHeight: 32)
    }
}
