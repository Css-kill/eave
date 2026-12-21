import AppKit
import NotchCommandCenterCore
import QuartzCore
import SwiftUI

enum NotchMotion {
    static var reduceMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    static func animation(_ token: NotchMotionToken, reduceMotion: Bool = Self.reduceMotion) -> Animation? {
        let timing = NotchMotionPolicy.timing(token)
        guard timing.duration > 0 else { return nil }

        if reduceMotion, token != .liveProgress {
            return .easeOut(duration: min(0.12, timing.duration))
        }

        switch timing.curve {
        case .cubic(let c1x, let c1y, let c2x, let c2y):
            return .timingCurve(c1x, c1y, c2x, c2y, duration: timing.duration)
        case .easeInOut:
            return .easeInOut(duration: timing.duration)
        case .easeOut:
            return .easeOut(duration: timing.duration)
        case .easeIn:
            return .easeIn(duration: timing.duration)
        case .linear:
            return .linear(duration: timing.duration)
        case .smooth:
            return .smooth(duration: timing.duration)
        case .spring(let response, let dampingFraction):
            return .spring(response: response, dampingFraction: dampingFraction)
        case .none:
            return nil
        }
    }

    static func timingFunction(_ token: NotchMotionToken) -> CAMediaTimingFunction? {
        let timing = NotchMotionPolicy.timing(token)
        switch timing.curve {
        case .cubic(let c1x, let c1y, let c2x, let c2y):
            return CAMediaTimingFunction(
                controlPoints: Float(c1x),
                Float(c1y),
                Float(c2x),
                Float(c2y)
            )
        case .easeInOut:
            return CAMediaTimingFunction(name: .easeInEaseOut)
        case .easeOut:
            return CAMediaTimingFunction(name: .easeOut)
        case .easeIn:
            return CAMediaTimingFunction(name: .easeIn)
        case .linear:
            return CAMediaTimingFunction(name: .linear)
        case .smooth:
            return CAMediaTimingFunction(name: .easeInEaseOut)
        case .spring:
            return CAMediaTimingFunction(name: .easeOut)
        case .none:
            return nil
        }
    }

    static func transition(
        _ token: NotchMotionToken,
        edge: Edge = .top,
        reduceMotion: Bool = Self.reduceMotion
    ) -> AnyTransition {
        switch NotchMotionPolicy.transition(token, reduceMotion: reduceMotion) {
        case .opacity:
            return .opacity
        case .offset(let points):
            return .opacity.combined(with: .offset(offset(for: edge, points: points)))
        case .scale(let scale):
            return .opacity.combined(with: .scale(scale: scale))
        case .none:
            return .identity
        }
    }

    static func moduleTransition(
        edge: Edge,
        reduceMotion: Bool = Self.reduceMotion
    ) -> AnyTransition {
        transition(.moduleSwitch, edge: edge, reduceMotion: reduceMotion)
    }

    static func listInsertTransition(reduceMotion: Bool = Self.reduceMotion) -> AnyTransition {
        transition(.listInsert, edge: .bottom, reduceMotion: reduceMotion)
    }

    static func listRemoveTransition(reduceMotion: Bool = Self.reduceMotion) -> AnyTransition {
        transition(.listRemove, reduceMotion: reduceMotion)
    }

    private static func offset(for edge: Edge, points: Double) -> CGSize {
        let distance = CGFloat(points)
        switch edge {
        case .top:
            return CGSize(width: 0, height: -distance)
        case .bottom:
            return CGSize(width: 0, height: distance)
        case .leading:
            return CGSize(width: -distance, height: 0)
        case .trailing:
            return CGSize(width: distance, height: 0)
        }
    }
}
