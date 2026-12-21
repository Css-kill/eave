import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("Transient events")
struct TransientEventsTests {
    @Test("event factories assign M3 priorities and durations")
    func eventFactoriesAssignPrioritiesAndDurations() {
        let date = Date(timeIntervalSince1970: 100)

        #expect(TransientEvent.media(.sample(title: "A"), postedAt: date).priority == 20)
        #expect(TransientEvent.media(.sample(title: "A"), postedAt: date).duration == 2.6)
        #expect(TransientEvent.volume(level: 0.5, muted: false, postedAt: date).priority == 30)
        #expect(TransientEvent.volume(level: 0.5, muted: false, postedAt: date).duration == 1.2)
        #expect(TransientEvent.brightness(level: 0.5, postedAt: date).priority == 30)
        #expect(TransientEvent.bluetoothDevice(name: "AirPods", connected: true, batteryLevel: nil, postedAt: date).priority == 40)
        #expect(TransientEvent.power(isCharging: true, percentage: 0.8, postedAt: date).priority == 50)
        #expect(TransientEvent.batteryLow(percentage: 0.08, postedAt: date).priority == 60)
    }

    @Test("arbiter coalesces same kind events and updates payload")
    func arbiterCoalescesSameKindEventsAndUpdatesPayload() throws {
        var arbiter = TransientEventArbiter()
        let firstDate = Date(timeIntervalSince1970: 100)
        let secondDate = Date(timeIntervalSince1970: 101)

        #expect(arbiter.post(.volume(level: 0.25, muted: false, postedAt: firstDate), now: firstDate) == .replaced)
        #expect(arbiter.post(.volume(level: 0.75, muted: true, postedAt: firstDate), now: secondDate) == .coalesced)

        let current = try #require(arbiter.current)
        #expect(current.kind == .volumeChanged(level: 0.75, muted: true))
        #expect(current.postedAt == secondDate)
    }

    @Test("arbiter replaces lower priority and rejects lower priority")
    func arbiterReplacesLowerPriorityAndRejectsLowerPriority() throws {
        var arbiter = TransientEventArbiter()
        let now = Date(timeIntervalSince1970: 100)

        #expect(arbiter.post(.volume(level: 0.4, muted: false, postedAt: now), now: now) == .replaced)
        #expect(arbiter.post(.power(isCharging: true, percentage: 0.83, postedAt: now), now: now) == .replaced)
        #expect(arbiter.post(.media(.sample(title: "Song"), postedAt: now), now: now) == .rejected)

        let current = try #require(arbiter.current)
        #expect(current.kind == .powerSourceChanged(isCharging: true, percentage: 0.83))
    }

    @Test("arbiter expires the active event")
    func arbiterExpiresTheActiveEvent() {
        var arbiter = TransientEventArbiter()
        let now = Date(timeIntervalSince1970: 100)

        _ = arbiter.post(.batteryLow(percentage: 0.08, postedAt: now), now: now)
        arbiter.expire()

        #expect(arbiter.current == nil)
    }

    @Test("presentation controller drops HUD while expanded")
    func presentationControllerDropsHUDWhileExpanded() {
        var controller = TransientEventPresentationController()
        let now = Date(timeIntervalSince1970: 100)

        let result = controller.post(.volume(level: 0.5, muted: false, postedAt: now), isExpanded: true, now: now)

        #expect(result == .droppedBecauseExpanded)
        #expect(controller.activeEvent == nil)
    }

    @Test("presentation controller accepts compact HUD events")
    func presentationControllerAcceptsCompactHUDEvents() throws {
        var controller = TransientEventPresentationController()
        let now = Date(timeIntervalSince1970: 100)
        let event = TransientEvent.volume(level: 0.5, muted: false, postedAt: now)

        let result = controller.post(event, isExpanded: false, now: now)

        guard case .accepted(let arbitration, let acceptedEvent) = result else {
            Issue.record("Expected accepted event")
            return
        }
        #expect(arbitration == .replaced)
        #expect(acceptedEvent.kind == .volumeChanged(level: 0.5, muted: false))
        #expect(try #require(controller.activeEvent).kind == acceptedEvent.kind)
    }

    @Test("presentation controller rejects lower priority events")
    func presentationControllerRejectsLowerPriorityEvents() throws {
        var controller = TransientEventPresentationController()
        let now = Date(timeIntervalSince1970: 100)

        _ = controller.post(.power(isCharging: true, percentage: 0.83, postedAt: now), isExpanded: false, now: now)
        let result = controller.post(.media(.sample(title: "Song"), postedAt: now), isExpanded: false, now: now)

        #expect(result == .rejected)
        #expect(try #require(controller.activeEvent).kind == .powerSourceChanged(isCharging: true, percentage: 0.83))
    }

    @Test("presentation controller expires transient surface")
    func presentationControllerExpiresTransientSurface() {
        var controller = TransientEventPresentationController()
        let now = Date(timeIntervalSince1970: 100)

        _ = controller.post(.batteryLow(percentage: 0.08, postedAt: now), isExpanded: false, now: now)
        let result = controller.expire(currentState: .transientEvent)

        #expect(result == .clearedAndCloseSurface)
        #expect(controller.activeEvent == nil)
    }

    @Test("presentation controller clears without closing non-transient surfaces")
    func presentationControllerClearsWithoutClosingNonTransientSurfaces() {
        var controller = TransientEventPresentationController()
        let now = Date(timeIntervalSince1970: 100)

        _ = controller.post(.batteryLow(percentage: 0.08, postedAt: now), isExpanded: false, now: now)
        let result = controller.expire(currentState: .open)

        #expect(result == .cleared)
        #expect(controller.activeEvent == nil)
    }

    @Test("presentation controller explicit clear closes transient surface")
    func presentationControllerExplicitClearClosesTransientSurface() {
        var controller = TransientEventPresentationController()
        let now = Date(timeIntervalSince1970: 100)

        _ = controller.post(.batteryLow(percentage: 0.08, postedAt: now), isExpanded: false, now: now)
        let result = controller.clear(currentState: .transientEvent)

        #expect(result == .clearedAndCloseSurface)
        #expect(controller.activeEvent == nil)
    }

    @Test("volume and bluetooth use the closed notch band layout")
    func volumeAndBluetoothUseClosedNotchBandLayout() {
        let bluetooth = TransientEvent.bluetoothDevice(
            name: "Bose Revolve+ II SoundLink",
            connected: true,
            batteryLevel: nil
        )
        let volume = TransientEvent.volume(level: 0.5, muted: false)
        let media = TransientEvent.media(.sample(title: "Song"))
        let geometry = NotchGeometry(hasNotch: true, notchWidth: 214, notchHeight: 32)

        #expect(TransientEventLayout.usesNotchEdgeHUD(for: bluetooth.kind))
        #expect(TransientEventLayout.usesNotchEdgeHUD(for: volume.kind))
        #expect(TransientEventLayout.usesNotchEdgeHUD(for: media.kind) == false)
        #expect(TransientEventLayout.surfaceHeight(baselineHeight: 32, geometry: geometry, kind: bluetooth.kind) == 32)
        #expect(TransientEventLayout.surfaceHeight(baselineHeight: 32, geometry: geometry, kind: volume.kind) == 32)
    }
}

@Suite("Media switch detector")
struct MediaSwitchDetectorTests {
    @Test("does not announce the first playable track")
    func doesNotAnnounceTheFirstPlayableTrack() {
        var detector = MediaSwitchDetector()

        let announcement = detector.update(from: .unavailable, to: .sample(title: "A", playbackState: .playing))

        #expect(announcement == nil)
    }

    @Test("announces track identity changes")
    func announcesTrackIdentityChanges() {
        var detector = MediaSwitchDetector()
        let first = MediaTrack.sample(title: "A", playbackState: .playing)
        let second = MediaTrack.sample(title: "B", playbackState: .playing)

        _ = detector.update(from: .unavailable, to: first)
        let announcement = detector.update(from: first, to: second)

        #expect(announcement == second)
    }

    @Test("announces playback state changes for the same track")
    func announcesPlaybackStateChangesForTheSameTrack() {
        var detector = MediaSwitchDetector()
        let playing = MediaTrack.sample(title: "A", playbackState: .playing)
        let paused = MediaTrack.sample(title: "A", playbackState: .paused)

        _ = detector.update(from: .unavailable, to: playing)
        let announcement = detector.update(from: playing, to: paused)

        #expect(announcement == paused)
    }

    @Test("resets identity when media becomes unavailable")
    func resetsIdentityWhenMediaBecomesUnavailable() {
        var detector = MediaSwitchDetector()

        _ = detector.update(from: .unavailable, to: .sample(title: "A", playbackState: .playing))
        _ = detector.update(from: .sample(title: "A", playbackState: .playing), to: .unavailable)
        let announcement = detector.update(from: .unavailable, to: .sample(title: "A", playbackState: .playing))

        #expect(announcement == nil)
    }
}

private extension MediaTrack {
    static func sample(title: String, playbackState: PlaybackState = .playing) -> MediaTrack {
        MediaTrack(
            title: title,
            artist: "Artist",
            album: "Album",
            duration: 180,
            position: 20,
            playbackState: playbackState,
            sourceName: "Music"
        )
    }
}
