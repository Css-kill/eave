import Foundation

public enum ClosedActivity: Equatable, Sendable {
    case idle
    case media(MediaTrack)
    case timer(remaining: TimeInterval)
    case mediaWithTimer(MediaTrack, remaining: TimeInterval)

    public static func derive(
        mediaEnabled: Bool,
        track: MediaTrack,
        timerEnabled: Bool,
        timerRunning: Bool,
        remaining: TimeInterval
    ) -> ClosedActivity {
        let mediaIsVisible = mediaEnabled
            && (track.playbackState == .playing || track.playbackState == .paused)
            && !track.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && track.title != MediaTrack.unavailable.title
        let timerIsVisible = timerEnabled && timerRunning && remaining > 0

        switch (mediaIsVisible, timerIsVisible) {
        case (true, true):
            return .mediaWithTimer(track, remaining: remaining)
        case (true, false):
            return .media(track)
        case (false, true):
            return .timer(remaining: remaining)
        case (false, false):
            return .idle
        }
    }

    public var hasContent: Bool {
        self != .idle
    }

    public var hasMediaProgress: Bool {
        switch self {
        case .media(let track), .mediaWithTimer(let track, _):
            return track.duration > 0
        case .idle, .timer:
            return false
        }
    }

    public var kind: ClosedActivityKind {
        switch self {
        case .idle:
            return .idle
        case .media:
            return .media
        case .timer:
            return .timer
        case .mediaWithTimer:
            return .mediaWithTimer
        }
    }
}

public enum ClosedActivityKind: Equatable, Sendable {
    case idle
    case media
    case timer
    case mediaWithTimer
}
