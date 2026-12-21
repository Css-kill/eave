import Foundation

public enum MediaSeekPlanner {
    public static func targetPosition(progress: Double, duration: TimeInterval) -> TimeInterval {
        guard duration.isFinite, duration > 0, progress.isFinite else { return 0 }
        return min(1, max(0, progress)) * duration
    }

    public static func targetPosition(
        current: TimeInterval,
        duration: TimeInterval,
        delta: TimeInterval
    ) -> TimeInterval {
        guard duration.isFinite, duration > 0 else { return 0 }
        let target = (current.isFinite ? current : 0) + (delta.isFinite ? delta : 0)
        return min(duration, max(0, target))
    }
}
