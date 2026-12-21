import Foundation

public enum TransientEventKind: Equatable, Sendable {
    case mediaTrackChanged(MediaTrack)
    case volumeChanged(level: Double, muted: Bool)
    case brightnessChanged(level: Double)
    case powerSourceChanged(isCharging: Bool, percentage: Double?)
    case batteryLow(percentage: Double)
    case bluetoothDevice(name: String, connected: Bool, batteryLevel: Double?)
    case clipboardGroupStep(ClipboardGroupStep)

    public var family: TransientEventFamily {
        switch self {
        case .mediaTrackChanged:
            return .media
        case .volumeChanged:
            return .volume
        case .brightnessChanged:
            return .brightness
        case .powerSourceChanged:
            return .power
        case .batteryLow:
            return .batteryLow
        case .bluetoothDevice:
            return .bluetooth
        case .clipboardGroupStep:
            return .clipboard
        }
    }
}

public enum TransientEventFamily: Equatable, Sendable {
    case media
    case volume
    case brightness
    case power
    case batteryLow
    case bluetooth
    case clipboard
}

public struct TransientEvent: Equatable, Sendable {
    public var kind: TransientEventKind
    public var priority: Int
    public var duration: TimeInterval
    public var postedAt: Date

    public init(kind: TransientEventKind, priority: Int, duration: TimeInterval, postedAt: Date) {
        self.kind = kind
        self.priority = priority
        self.duration = duration
        self.postedAt = postedAt
    }

    public static func media(_ track: MediaTrack, postedAt: Date = Date()) -> TransientEvent {
        TransientEvent(kind: .mediaTrackChanged(track), priority: 20, duration: 2.6, postedAt: postedAt)
    }

    public static func volume(level: Double, muted: Bool, postedAt: Date = Date()) -> TransientEvent {
        TransientEvent(kind: .volumeChanged(level: clampedLevel(level), muted: muted), priority: 30, duration: 1.2, postedAt: postedAt)
    }

    public static func brightness(level: Double, postedAt: Date = Date()) -> TransientEvent {
        TransientEvent(kind: .brightnessChanged(level: clampedLevel(level)), priority: 30, duration: 1.2, postedAt: postedAt)
    }

    public static func power(isCharging: Bool, percentage: Double?, postedAt: Date = Date()) -> TransientEvent {
        TransientEvent(kind: .powerSourceChanged(isCharging: isCharging, percentage: percentage.map(clampedLevel)), priority: 50, duration: 3.0, postedAt: postedAt)
    }

    public static func batteryLow(percentage: Double, postedAt: Date = Date()) -> TransientEvent {
        TransientEvent(kind: .batteryLow(percentage: clampedLevel(percentage)), priority: 60, duration: 3.0, postedAt: postedAt)
    }

    public static func bluetoothDevice(
        name: String,
        connected: Bool,
        batteryLevel: Double?,
        postedAt: Date = Date()
    ) -> TransientEvent {
        let displayName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? ProductText.text(.bluetoothDevice)
            : name.trimmingCharacters(in: .whitespacesAndNewlines)
        return TransientEvent(
            kind: .bluetoothDevice(name: displayName, connected: connected, batteryLevel: batteryLevel.map(clampedLevel)),
            priority: 40,
            duration: 3.0,
            postedAt: postedAt
        )
    }

    /// Answers a key the user just pressed, so it goes ahead of everything else.
    public static func clipboardGroupStep(_ step: ClipboardGroupStep, postedAt: Date = Date()) -> TransientEvent {
        TransientEvent(kind: .clipboardGroupStep(step), priority: 70, duration: 2.0, postedAt: postedAt)
    }

    private static func clampedLevel(_ value: Double) -> Double {
        min(1, max(0, value))
    }
}

public enum TransientArbitration: Equatable, Sendable {
    case replaced
    case coalesced
    case rejected
}

public struct TransientEventArbiter: Sendable {
    public private(set) var current: TransientEvent?

    public init(current: TransientEvent? = nil) {
        self.current = current
    }

    @discardableResult
    public mutating func post(_ event: TransientEvent, now: Date = Date()) -> TransientArbitration {
        var event = event
        event.postedAt = now

        guard let current else {
            self.current = event
            return .replaced
        }

        if current.kind.family == event.kind.family {
            self.current = event
            return .coalesced
        }

        guard event.priority >= current.priority else {
            return .rejected
        }

        self.current = event
        return .replaced
    }

    public mutating func expire() {
        current = nil
    }
}

public enum TransientEventPresentationResult: Equatable, Sendable {
    case droppedBecauseExpanded
    case rejected
    case accepted(arbitration: TransientArbitration, event: TransientEvent)
}

public enum TransientEventExpirationResult: Equatable, Sendable {
    case cleared
    case clearedAndCloseSurface
}

public struct TransientEventPresentationController: Sendable {
    private var arbiter = TransientEventArbiter()
    public private(set) var activeEvent: TransientEvent?

    public init() {}

    @discardableResult
    public mutating func post(
        _ event: TransientEvent,
        isExpanded: Bool,
        now: Date = Date()
    ) -> TransientEventPresentationResult {
        guard !isExpanded else {
            return .droppedBecauseExpanded
        }

        let arbitration = arbiter.post(event, now: now)
        guard arbitration != .rejected, let current = arbiter.current else {
            return .rejected
        }

        activeEvent = current
        return .accepted(arbitration: arbitration, event: current)
    }

    public mutating func clear() {
        arbiter.expire()
        activeEvent = nil
    }

    public mutating func clear(currentState: NotchSurfaceState) -> TransientEventExpirationResult {
        clear()
        return currentState == .transientEvent ? .clearedAndCloseSurface : .cleared
    }

    public mutating func expire(currentState: NotchSurfaceState) -> TransientEventExpirationResult {
        clear(currentState: currentState)
    }
}
