import Foundation

public enum CountdownTimerPhase: String, Codable, Equatable, Sendable {
    case idle
    case running
    case paused
    case completed
}

public enum CountdownTimerTickResult: String, Codable, Equatable, Sendable {
    case idle
    case running
    case completed
}

public struct CountdownTimerModel: Codable, Equatable, Sendable {
    public private(set) var phase: CountdownTimerPhase
    public private(set) var duration: TimeInterval
    public private(set) var startedAt: Date?
    /// Time left when paused; `nil` otherwise.
    public private(set) var pausedRemaining: TimeInterval?

    /// Running or paused: a countdown is in progress.
    public var isActive: Bool {
        phase == .running || phase == .paused
    }

    public init(phase: CountdownTimerPhase = .idle, duration: TimeInterval = 0, startedAt: Date? = nil) {
        self.phase = phase
        self.duration = duration
        self.startedAt = startedAt
    }

    public mutating func start(duration: TimeInterval, now: Date = Date()) {
        self.duration = max(1, duration)
        self.startedAt = now
        self.pausedRemaining = nil
        self.phase = .running
    }

    public mutating func cancel() {
        duration = 0
        startedAt = nil
        pausedRemaining = nil
        phase = .idle
    }

    public mutating func pause(now: Date = Date()) {
        guard phase == .running, let startedAt else { return }
        pausedRemaining = max(1, duration - now.timeIntervalSince(startedAt))
        self.startedAt = nil
        phase = .paused
    }

    public mutating func resume(now: Date = Date()) {
        guard phase == .paused, let pausedRemaining else { return }
        startedAt = now.addingTimeInterval(-(duration - pausedRemaining))
        self.pausedRemaining = nil
        phase = .running
    }

    /// Adds time to the countdown in progress, moving its end later.
    public mutating func add(_ seconds: TimeInterval) {
        guard isActive, seconds > 0 else { return }
        duration += seconds
        if let pausedRemaining {
            self.pausedRemaining = pausedRemaining + seconds
        }
    }

    /// Sets the time left, keeping the time already counted. The total grows
    /// or shrinks to match, so the end moves with it.
    public mutating func setRemaining(_ seconds: TimeInterval, now: Date = Date()) {
        guard isActive else { return }
        let remaining = max(1, seconds)
        if phase == .paused, let pausedRemaining {
            duration = (duration - pausedRemaining) + remaining
            self.pausedRemaining = remaining
        } else if let startedAt {
            duration = max(0, now.timeIntervalSince(startedAt)) + remaining
        }
    }

    /// Time already counted down.
    public func elapsedSeconds(now: Date = Date()) -> Int {
        guard isActive else { return 0 }
        return max(0, Int(duration) - remainingSeconds(now: now))
    }

    public func remainingSeconds(now: Date = Date()) -> Int {
        if phase == .paused, let pausedRemaining {
            return max(0, Int(ceil(pausedRemaining)))
        }
        guard phase == .running, let startedAt else { return 0 }
        let elapsed = now.timeIntervalSince(startedAt)
        return max(0, Int(ceil(duration - elapsed)))
    }

    public func remainingFraction(now: Date = Date()) -> Double {
        guard isActive, duration > 0 else { return 0 }
        return min(1, max(0, Double(remainingSeconds(now: now)) / duration))
    }

    public mutating func seekRemaining(fraction: Double, now: Date = Date()) {
        guard isActive, duration > 0 else { return }
        let clampedFraction = min(1, max(0, fraction))
        let remaining = max(1, duration * clampedFraction)
        if phase == .paused {
            pausedRemaining = remaining
        } else {
            startedAt = now.addingTimeInterval(-(duration - remaining))
        }
    }

    @discardableResult
    public mutating func tick(now: Date = Date()) -> CountdownTimerTickResult {
        switch phase {
        case .idle:
            return .idle
        case .paused:
            return .running
        case .completed:
            phase = .idle
            startedAt = nil
            duration = 0
            return .idle
        case .running:
            if remainingSeconds(now: now) == 0 {
                phase = .completed
                return .completed
            }
            return .running
        }
    }
}
