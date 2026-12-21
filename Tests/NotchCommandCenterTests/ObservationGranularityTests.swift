import AppKit
import Testing
@testable import NotchCommandCenter
import NotchCommandCenterCore

/// Guards the once-per-second app tick: it must only invalidate observers of
/// state that actually changed, never the whole view tree.
@MainActor
@Suite("Observation granularity")
struct ObservationGranularityTests {
    @Test("ticking an idle timer invalidates nothing")
    func tickingAnIdleTimerInvalidatesNothing() {
        let model = AppModel.preview(settings: .default)

        let invalidated = invalidates({
            model.tickTimer()
        }, observerReading: {
            _ = model.timer.countdown
            _ = model.timer.remainingSeconds
            _ = model.closedActivity
        })

        #expect(!invalidated)
    }

    @Test("starting a timer invalidates the closed activity")
    func startingATimerInvalidatesTheClosedActivity() {
        let model = AppModel.preview(settings: .default)

        let invalidated = invalidates({
            model.startTimer(duration: 120)
        }, observerReading: {
            _ = model.closedActivity
        })

        #expect(invalidated)
        #expect(model.timer.remainingSeconds == 120)
    }

    @Test("playback progress only invalidates observers of the track")
    func playbackProgressOnlyInvalidatesObserversOfTheTrack() {
        let model = AppModel.preview(settings: .default)
        model.updateMedia(.sample(position: 10))

        let unrelatedInvalidated = invalidates({
            model.media.advanceProgress(by: 1)
        }, observerReading: {
            _ = model.surfaceState
            _ = model.settings
            _ = model.selectedModule
            _ = model.clipboard.history
            _ = model.fileShelf.shelf
            _ = model.stats.snapshot
            _ = model.today.calendar
            _ = model.timer.countdown
            _ = model.media.artworkImage
            _ = model.media.accent
            _ = model.media.systemVolume
        })
        let trackInvalidated = invalidates({
            model.media.advanceProgress(by: 1)
        }, observerReading: {
            _ = model.media.track
        })

        #expect(!unrelatedInvalidated)
        #expect(trackInvalidated)
        #expect(model.media.track.position == 12)
    }

    @Test("re-reading an unchanged track invalidates nothing")
    func reReadingAnUnchangedTrackInvalidatesNothing() {
        let model = AppModel.preview(settings: .default)
        var paused = MediaTrack.sample(position: 10)
        paused.playbackState = .paused
        model.updateMedia(paused)

        let invalidated = invalidates({
            model.updateMedia(paused)
            model.media.advanceProgress(by: 1)
        }, observerReading: {
            _ = model.media.track
            _ = model.closedActivity
        })

        #expect(!invalidated)
    }

    @Test("unchanged snapshots invalidate nothing")
    func unchangedSnapshotsInvalidateNothing() {
        let model = AppModel.preview(settings: .default)
        let volume = SystemVolumeSnapshot(level: 0.4, muted: false)
        let report = DiagnosticsReport(items: [DiagnosticItem(name: "Window", status: .ok, detail: "active")])
        model.media.updateSystemVolume(volume)
        model.diagnostics.update(report)

        let invalidated = invalidates({
            model.media.updateAudioLevel(.empty)
            model.media.updateSystemVolume(volume)
            model.stats.update(.empty)
            model.diagnostics.update(report)
            model.today.updateCalendar(CalendarPreview())
        }, observerReading: {
            _ = model.media.audioLevel
            _ = model.media.systemVolume
            _ = model.stats.snapshot
            _ = model.diagnostics.report
            _ = model.today.calendar
        })

        #expect(!invalidated)
    }

    @Test("artwork is decoded once per artwork change")
    func artworkIsDecodedOncePerArtworkChange() throws {
        let model = AppModel.preview(settings: .default)
        let artwork = try #require(Self.pngData(color: NSColor(deviceRed: 1, green: 0.2, blue: 0.5, alpha: 1)))
        model.updateMedia(.sample(position: 10, artworkData: artwork))
        let decoded = try #require(model.media.artworkImage)

        model.media.advanceProgress(by: 1)
        model.updateMedia(.sample(position: 30, artworkData: artwork))
        #expect(model.media.artworkImage === decoded)

        let nextArtwork = try #require(Self.pngData(color: NSColor(deviceRed: 0, green: 0.6, blue: 0.7, alpha: 1)))
        #expect(nextArtwork != artwork)
        model.updateMedia(.sample(position: 0, artworkData: nextArtwork))
        #expect(model.media.artworkImage != nil)
        #expect(model.media.artworkImage !== decoded)
    }

    @Test("a moment without artwork keeps the last artwork on screen")
    func briefMissingArtworkKeepsTheImage() async throws {
        let model = AppModel.preview(settings: .default)
        model.media.artworkClearDelay = .milliseconds(80)
        let artwork = try #require(Self.pngData(color: NSColor(deviceRed: 1, green: 0.2, blue: 0.5, alpha: 1)))
        model.updateMedia(.sample(position: 10, artworkData: artwork))
        let decoded = try #require(model.media.artworkImage)

        // Players often report a new song, or a pause, before its artwork.
        model.updateMedia(.sample(position: 0))
        #expect(model.media.artworkImage === decoded)

        // Waits for the clear instead of a fixed time: a busy main thread,
        // such as another test creating a menu bar item, can delay it.
        let deadline = ContinuousClock.now + .seconds(2)
        while model.media.artworkImage != nil, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(model.media.artworkImage == nil)
    }

    @Test("artwork that follows within the grace period replaces the old one directly")
    func artworkArrivingSoonIsNeverCleared() async throws {
        let model = AppModel.preview(settings: .default)
        model.media.artworkClearDelay = .milliseconds(80)
        let artwork = try #require(Self.pngData(color: NSColor(deviceRed: 1, green: 0.2, blue: 0.5, alpha: 1)))
        let next = try #require(Self.pngData(color: NSColor(deviceRed: 0, green: 0.6, blue: 0.7, alpha: 1)))
        model.updateMedia(.sample(position: 10, artworkData: artwork))
        model.updateMedia(.sample(position: 0))
        model.updateMedia(.sample(position: 0.1, artworkData: next))
        let replaced = try #require(model.media.artworkImage)

        try await Task.sleep(for: .milliseconds(250))
        #expect(model.media.artworkImage === replaced)
    }

    private static func pngData(color: NSColor) -> Data? {
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: 4,
            pixelsHigh: 4,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return nil
        }
        for x in 0..<4 {
            for y in 0..<4 {
                bitmap.setColor(color, atX: x, y: y)
            }
        }
        return bitmap.representation(using: .png, properties: [:])
    }
}

private extension MediaTrack {
    static func sample(position: TimeInterval, artworkData: Data? = nil) -> MediaTrack {
        MediaTrack(
            title: "Song",
            artist: "Artist",
            album: "Album",
            duration: 200,
            position: position,
            playbackState: .playing,
            sourceName: "Music",
            sourceBundleIdentifier: "com.apple.Music",
            artworkData: artworkData
        )
    }
}
