import Foundation
import NotchCommandCenterCore
import Observation

/// Countdown timer state. `remainingSeconds` is stored (rather than derived
/// from the clock on every read) so observers are only invalidated when the
/// displayed value actually changes.
@MainActor
@Observable
final class TimerFeature {
    private(set) var countdown = CountdownTimerModel()
    private(set) var remainingSeconds = 0

    /// A countdown is in progress, counting or paused.
    var isRunning: Bool {
        countdown.isActive
    }

    var isPaused: Bool {
        countdown.phase == .paused
    }

    var elapsedSeconds: Int {
        countdown.elapsedSeconds()
    }

    var remainingFraction: Double {
        guard isRunning, countdown.duration > 0 else { return 0 }
        return min(1, max(0, Double(remainingSeconds) / countdown.duration))
    }

    func start(duration: TimeInterval) {
        countdown.start(duration: duration)
        refreshRemaining()
    }

    func cancel() {
        guard countdown.phase != .idle else { return }
        countdown.cancel()
        refreshRemaining()
    }

    func pause() {
        countdown.pause()
        refreshRemaining()
    }

    func resume() {
        countdown.resume()
        refreshRemaining()
    }

    func add(_ seconds: TimeInterval) {
        countdown.add(seconds)
        refreshRemaining()
    }

    func setRemaining(_ seconds: TimeInterval) {
        guard isRunning else { return }
        countdown.setRemaining(seconds)
        refreshRemaining()
    }

    /// Advances the countdown. An idle timer is left untouched so the
    /// once-per-second app tick does not invalidate any observer.
    @discardableResult
    func tick() -> CountdownTimerTickResult {
        guard countdown.phase != .idle else { return .idle }
        let result = countdown.tick()
        refreshRemaining()
        return result
    }

    private func refreshRemaining() {
        let remaining = countdown.remainingSeconds()
        guard remaining != remainingSeconds else { return }
        remainingSeconds = remaining
    }
}
