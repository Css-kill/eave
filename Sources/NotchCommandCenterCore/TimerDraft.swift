import Foundation

public struct TimerDraft: Codable, Equatable, Sendable {
    public static let minimumMinutes = 1
    public static let maximumMinutes = 180

    public private(set) var minutes: Int

    public init(minutes: Int = 10) {
        self.minutes = Self.clamped(minutes)
    }

    public var duration: TimeInterval {
        TimeInterval(minutes * 60)
    }

    public mutating func selectPreset(minutes: Int) {
        self.minutes = Self.clamped(minutes)
    }

    public mutating func adjust(by delta: Int) {
        minutes = Self.clamped(minutes + delta)
    }

    private static func clamped(_ minutes: Int) -> Int {
        min(maximumMinutes, max(minimumMinutes, minutes))
    }
}
