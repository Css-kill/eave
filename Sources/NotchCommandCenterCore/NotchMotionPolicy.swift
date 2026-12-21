import Foundation

public enum NotchMotionToken: String, CaseIterable, Sendable {
    case surfaceOpen
    case surfaceClose
    case surfacePreview
    case surfaceResize
    case moduleSwitch
    case controlPress
    case hoverReveal
    case surfaceGesture
    case parallaxTrack
    case parallaxSettle
    case dataUpdate
    case liveProgress
    case ambientFade
    case hudIn
    case hudOut
    case listInsert
    case listRemove
    case instant
}

public enum NotchMotionCurve: Equatable, Sendable {
    case cubic(Double, Double, Double, Double)
    case easeInOut
    case easeOut
    case easeIn
    case linear
    case smooth
    case spring(response: Double, dampingFraction: Double)
    case none
}

public struct NotchMotionTiming: Equatable, Sendable {
    public let token: NotchMotionToken
    public let curve: NotchMotionCurve
    public let duration: TimeInterval

    public init(token: NotchMotionToken, curve: NotchMotionCurve, duration: TimeInterval) {
        self.token = token
        self.curve = curve
        self.duration = duration
    }
}

public struct NotchSurfaceOpenChoreography: Equatable, Sendable {
    public let surfaceToken: NotchMotionToken
    public let surfaceDuration: TimeInterval
    public let selectorRevealDelay: TimeInterval
    public let contentRevealDelay: TimeInterval
    public let contentRevealDuration: TimeInterval
    public let contentTravel: Double
    public let expandedViewAttachesImmediately: Bool
    public let selectorStartsAtSurfaceEdge: Bool
    public let occlusionBandAnchored: Bool

    public init(
        surfaceToken: NotchMotionToken,
        surfaceDuration: TimeInterval,
        selectorRevealDelay: TimeInterval,
        contentRevealDelay: TimeInterval,
        contentRevealDuration: TimeInterval,
        contentTravel: Double,
        expandedViewAttachesImmediately: Bool,
        selectorStartsAtSurfaceEdge: Bool,
        occlusionBandAnchored: Bool
    ) {
        self.surfaceToken = surfaceToken
        self.surfaceDuration = surfaceDuration
        self.selectorRevealDelay = selectorRevealDelay
        self.contentRevealDelay = contentRevealDelay
        self.contentRevealDuration = contentRevealDuration
        self.contentTravel = contentTravel
        self.expandedViewAttachesImmediately = expandedViewAttachesImmediately
        self.selectorStartsAtSurfaceEdge = selectorStartsAtSurfaceEdge
        self.occlusionBandAnchored = occlusionBandAnchored
    }
}

public enum NotchMotionTransition: Equatable, Sendable {
    case opacity
    case offset(points: Double)
    case scale(Double)
    case none
}

public enum NotchMotionPolicy {
    public static func timing(_ token: NotchMotionToken) -> NotchMotionTiming {
        switch token {
        case .surfaceOpen:
            NotchMotionTiming(token: token, curve: .spring(response: 0.42, dampingFraction: 0.80), duration: 0.42)
        case .surfaceClose:
            NotchMotionTiming(token: token, curve: .spring(response: 0.45, dampingFraction: 1.00), duration: 0.45)
        case .surfacePreview:
            NotchMotionTiming(token: token, curve: .spring(response: 0.30, dampingFraction: 0.78), duration: 0.30)
        case .surfaceResize:
            NotchMotionTiming(token: token, curve: .smooth, duration: 0.28)
        case .moduleSwitch:
            NotchMotionTiming(token: token, curve: .cubic(0.25, 0.0, 0.20, 1.0), duration: 0.20)
        case .controlPress:
            NotchMotionTiming(token: token, curve: .spring(response: 0.30, dampingFraction: 0.30), duration: 0.30)
        case .hoverReveal:
            NotchMotionTiming(token: token, curve: .easeOut, duration: 0.12)
        case .surfaceGesture:
            NotchMotionTiming(token: token, curve: .smooth, duration: 0.22)
        case .parallaxTrack:
            NotchMotionTiming(token: token, curve: .spring(response: 0.10, dampingFraction: 0.50), duration: 0.10)
        case .parallaxSettle:
            NotchMotionTiming(token: token, curve: .spring(response: 0.35, dampingFraction: 0.60), duration: 0.35)
        case .dataUpdate:
            NotchMotionTiming(token: token, curve: .easeOut, duration: 0.45)
        case .liveProgress:
            NotchMotionTiming(token: token, curve: .linear, duration: 1.0)
        case .ambientFade:
            NotchMotionTiming(token: token, curve: .easeInOut, duration: 0.50)
        case .hudIn:
            NotchMotionTiming(token: token, curve: .cubic(0.18, 0.0, 0.12, 1.0), duration: 0.24)
        case .hudOut:
            NotchMotionTiming(token: token, curve: .easeOut, duration: 0.18)
        case .listInsert:
            NotchMotionTiming(token: token, curve: .spring(response: 0.26, dampingFraction: 0.82), duration: 0.22)
        case .listRemove:
            NotchMotionTiming(token: token, curve: .easeIn, duration: 0.16)
        case .instant:
            NotchMotionTiming(token: token, curve: .none, duration: 0)
        }
    }

    public static func surfaceTiming(
        to state: NotchSurfaceState,
        isSameStateResize: Bool = false
    ) -> NotchMotionTiming {
        if isSameStateResize {
            return timing(.surfaceResize)
        }

        switch state {
        case .hoverPreview:
            return timing(.surfacePreview)
        case .open, .pinned:
            return timing(.surfaceOpen)
        case .closed:
            return timing(.surfaceClose)
        case .transientEvent:
            return timing(.hudIn)
        case .hidden:
            return timing(.instant)
        }
    }

    public static func transition(
        _ token: NotchMotionToken,
        reduceMotion: Bool
    ) -> NotchMotionTransition {
        if reduceMotion {
            switch token {
            case .liveProgress, .instant:
                return .none
            default:
                return .opacity
            }
        }

        switch token {
        case .moduleSwitch:
            return .offset(points: 8)
        case .surfaceOpen, .surfaceClose, .surfacePreview, .surfaceResize, .hudIn, .hudOut:
            return .offset(points: 4)
        case .listInsert:
            return .offset(points: 6)
        case .listRemove:
            return .opacity
        case .controlPress:
            return .scale(0.98)
        case .hoverReveal, .surfaceGesture, .parallaxTrack, .parallaxSettle, .dataUpdate, .ambientFade:
            return .opacity
        case .liveProgress, .instant:
            return .none
        }
    }

    public static func surfaceOpenChoreography() -> NotchSurfaceOpenChoreography {
        let surface = timing(.surfaceOpen)
        return NotchSurfaceOpenChoreography(
            surfaceToken: surface.token,
            surfaceDuration: surface.duration,
            selectorRevealDelay: 0,
            contentRevealDelay: 0,
            contentRevealDuration: 0,
            contentTravel: 0,
            expandedViewAttachesImmediately: true,
            selectorStartsAtSurfaceEdge: false,
            occlusionBandAnchored: true
        )
    }
}
