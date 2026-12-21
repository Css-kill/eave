import Testing
@testable import NotchCommandCenter
import NotchCommandCenterCore

@MainActor
@Suite("App model hover transition")
struct AppModelHoverTransitionTests {
    @Test("mouse hover opens the expanded surface in a single state change")
    func mouseHoverOpensExpandedSurfaceInSingleStateChange() async throws {
        var settings = AppSettings.default
        settings.hoverOpenDelay = 0.01
        let model = AppModel.preview(settings: settings)
        var states: [NotchSurfaceState] = []
        model.surfaceStateDidChange = { states.append($0) }

        model.mouseEnteredSurface()

        #expect(model.surfaceState == .closed)
        #expect(states.isEmpty)

        try await waitUntil { model.surfaceState == .open }

        #expect(model.surfaceState == .open)
        #expect(states == [.open])
    }

    @Test("interaction lease prevents hover close until the interaction ends")
    func interactionLeasePreventsHoverCloseUntilInteractionEnds() async throws {
        var settings = AppSettings.default
        settings.hoverCloseDelay = 0.01
        let model = AppModel.preview(settings: settings)
        model.mouseInsideSurface = { false }
        model.handle(.moduleRequestedOpen)

        let lease = model.beginInteractionLease()
        model.mouseExitedSurface()
        try await Task.sleep(for: .milliseconds(40))
        #expect(model.surfaceState == .open)

        model.endInteractionLease(lease)
        try await waitUntil { model.surfaceState == .closed }
        #expect(model.surfaceState == .closed)
    }

    /// Other suites share the main thread, so a fixed sleep can end before the
    /// delayed work has had its turn.
    private func waitUntil(_ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(2)
        while !condition(), ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    @Test("no command is sent for a song that cannot be controlled, as another app would get it")
    func uncontrollableSongSendsNoCommand() {
        let model = AppModel.preview(settings: .default)
        var received = 0
        model.mediaActionRequested = { _ in received += 1 }
        func show(_ isControllable: Bool) {
            model.updateMedia(MediaTrack(
                title: "Song", artist: "", album: "", duration: 200, position: 10, playbackState: .playing,
                sourceName: "Player", sourceBundleIdentifier: "com.player", isControllable: isControllable
            ))
        }

        show(false)
        model.performMediaAction(.playPause)
        model.seekMedia(by: 10)
        #expect(received == 0)
        #expect(model.media.track.position == 10)

        show(true)
        model.performMediaAction(.playPause)
        #expect(received == 1)
    }

    @Test("media action is forwarded to the app delegate callback")
    func mediaActionIsForwardedToTheAppDelegateCallback() {
        let model = AppModel.preview(settings: .default)
        var receivedPlayPause = false
        model.mediaActionRequested = { action in
            if case .playPause = action {
                receivedPlayPause = true
            }
        }

        model.performMediaAction(.playPause)

        #expect(receivedPlayPause)
    }

    @Test("module switch direction describes the switch being rendered")
    func moduleSwitchDirectionDescribesTheSwitchBeingRendered() throws {
        let model = AppModel.preview(settings: .default)
        let modules = FeatureID.allCases.filter { model.settings.isEnabled($0) }
        try #require(modules.count >= 2)
        #expect(model.selectedModule == modules[0])

        model.selectModule(modules[1])
        #expect(model.moduleSwitchIsForward)

        model.selectModule(modules[0])
        #expect(!model.moduleSwitchIsForward)
    }
}
