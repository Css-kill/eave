import Foundation

public struct MediaSeekGestureThrottle: Equatable, Sendable {
    public var minimumInterval: TimeInterval
    private var lastAcceptedAt: Date?

    public init(minimumInterval: TimeInterval = 0.2) {
        self.minimumInterval = max(0, minimumInterval)
    }

    public mutating func shouldAccept(at date: Date) -> Bool {
        guard let lastAcceptedAt else {
            self.lastAcceptedAt = date
            return true
        }

        guard date.timeIntervalSince(lastAcceptedAt) >= minimumInterval else {
            return false
        }

        self.lastAcceptedAt = date
        return true
    }

    public mutating func reset() {
        lastAcceptedAt = nil
    }
}
