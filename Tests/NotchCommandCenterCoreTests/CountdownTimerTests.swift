import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("Countdown timer")
struct CountdownTimerTests {
    @Test("preset selection changes draft without starting countdown")
    func presetSelectionChangesDraftWithoutStartingCountdown() {
        var draft = TimerDraft(minutes: 10)
        let timer = CountdownTimerModel()

        draft.selectPreset(minutes: 25)

        #expect(draft.minutes == 25)
        #expect(draft.duration == TimeInterval(25 * 60))
        #expect(timer.phase == .idle)
        #expect(timer.duration == 0)
    }

    @Test("manual timer draft adjustments clamp to supported range")
    func manualTimerDraftAdjustmentsClampToSupportedRange() {
        var draft = TimerDraft(minutes: 10)

        draft.adjust(by: 300)
        #expect(draft.minutes == TimerDraft.maximumMinutes)

        draft.adjust(by: -300)
        #expect(draft.minutes == TimerDraft.minimumMinutes)
    }

    @Test("counts down from a preset and completes once")
    func countsDownFromPresetAndCompletesOnce() {
        let start = Date(timeIntervalSince1970: 100)
        var timer = CountdownTimerModel()

        timer.start(duration: 60, now: start)
        #expect(timer.remainingSeconds(now: start.addingTimeInterval(25)) == 35)
        #expect(timer.tick(now: start.addingTimeInterval(60)) == .completed)
        #expect(timer.tick(now: start.addingTimeInterval(65)) == .idle)
    }

    @Test("remaining fraction decreases with elapsed time")
    func remainingFractionDecreasesWithElapsedTime() {
        let start = Date(timeIntervalSince1970: 100)
        var timer = CountdownTimerModel()

        timer.start(duration: 600, now: start)

        #expect(timer.remainingFraction(now: start) == 1)
        #expect(timer.remainingFraction(now: start.addingTimeInterval(150)) == 0.75)
        #expect(timer.remainingFraction(now: start.addingTimeInterval(300)) == 0.5)
    }

    @Test("seeking running timer updates remaining time without changing duration")
    func seekingRunningTimerUpdatesRemainingTimeWithoutChangingDuration() {
        let start = Date(timeIntervalSince1970: 100)
        let seekTime = start.addingTimeInterval(240)
        var timer = CountdownTimerModel()

        timer.start(duration: 600, now: start)
        timer.seekRemaining(fraction: 0.25, now: seekTime)

        #expect(timer.phase == .running)
        #expect(timer.duration == 600)
        #expect(timer.remainingSeconds(now: seekTime) == 150)
        #expect(timer.remainingFraction(now: seekTime) == 0.25)
    }

    @Test("setting the time left keeps the elapsed time")
    func settingTheTimeLeftKeepsTheElapsedTime() {
        var timer = CountdownTimerModel()
        let start = Date(timeIntervalSince1970: 1_000)
        let later = start.addingTimeInterval(120)

        timer.start(duration: 600, now: start)
        timer.setRemaining(900, now: later)

        #expect(timer.remainingSeconds(now: later) == 900)
        #expect(timer.elapsedSeconds(now: later) == 120)
        #expect(timer.duration == 1_020)

        timer.pause(now: later)
        timer.setRemaining(60, now: later)
        #expect(timer.remainingSeconds(now: later) == 60)
        #expect(timer.elapsedSeconds(now: later) == 120)
    }

    @Test("cancel returns timer to idle")
    func cancelReturnsTimerToIdle() {
        var timer = CountdownTimerModel()

        timer.start(duration: 300, now: Date())
        timer.cancel()

        #expect(timer.phase == .idle)
        #expect(timer.remainingSeconds(now: Date()) == 0)
    }

    @Test("pausing freezes the time left and resuming carries on from it")
    func pausingFreezesTheTimeLeftAndResumingCarriesOnFromIt() {
        let start = Date(timeIntervalSince1970: 1_000)
        var timer = CountdownTimerModel()
        timer.start(duration: 600, now: start)
        timer.pause(now: start.addingTimeInterval(100))
        #expect(timer.phase == .paused)
        #expect(timer.remainingSeconds(now: start.addingTimeInterval(400)) == 500)
        #expect(timer.tick(now: start.addingTimeInterval(900)) == .running)

        timer.resume(now: start.addingTimeInterval(1_000))
        #expect(timer.remainingSeconds(now: start.addingTimeInterval(1_050)) == 450)
        #expect(timer.elapsedSeconds(now: start.addingTimeInterval(1_050)) == 150)
    }

    @Test("adding time moves the end later whether running or paused")
    func addingTimeMovesTheEndLaterWhetherRunningOrPaused() {
        let start = Date(timeIntervalSince1970: 1_000)
        var timer = CountdownTimerModel()
        timer.start(duration: 300, now: start)
        timer.add(60)
        #expect(timer.remainingSeconds(now: start) == 360)
        timer.pause(now: start.addingTimeInterval(60))
        timer.add(300)
        #expect(timer.remainingSeconds(now: start.addingTimeInterval(500)) == 600)
        #expect(timer.duration == 660)
    }
}
