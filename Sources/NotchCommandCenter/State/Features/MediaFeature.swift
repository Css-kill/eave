import AppKit
import Foundation
import NotchCommandCenterCore
import Observation

/// Now-playing state: the current track, its decoded artwork and accent,
/// the audio visualizer samples and the system volume.
@MainActor
@Observable
final class MediaFeature {
    private(set) var track: MediaTrack = .unavailable
    /// Decoded once per artwork change so views never decode inside `body`.
    private(set) var artworkImage: NSImage?
    private(set) var accent: AccentColor?
    private(set) var audioLevel: AudioLevelSnapshot = .empty
    private(set) var systemVolume: SystemVolumeSnapshot = .unavailable
    private(set) var isScrubbing = false
    /// Every app that could be shown, one track each; empty or a single
    /// entry means there is nothing to switch between.
    private(set) var sources: [MediaTrack] = []
    /// The app the user picked to show and control; nil follows Now Playing.
    private(set) var pinnedSource: String?
    /// Timed lyrics for the song now playing, once a lookup has found them.
    private(set) var lyrics: Lyrics?
    /// The song the lyrics belong to (`LyricsQuery.cacheKey`); nil when
    /// nothing is being looked up.
    private(set) var lyricsKey: String?

    @ObservationIgnored private var switchDetector = MediaSwitchDetector()
    @ObservationIgnored private var artworkGeneration = 0
    /// How long the last artwork stays up when a track arrives without
    /// any: players report a new song, or a pause, a moment before its
    /// artwork, and clearing at once flashes the app icon in between.
    @ObservationIgnored var artworkClearDelay: Duration = .seconds(1)

    /// Applies a freshly read track. Returns the track to announce when the
    /// song or its playback state changed, otherwise `nil`.
    @discardableResult
    func update(_ newTrack: MediaTrack) -> MediaTrack? {
        let previous = track
        guard previous != newTrack else { return nil }

        if
            previous.playbackState != newTrack.playbackState ||
            previous.sourceName != newTrack.sourceName ||
            previous.sourceBundleIdentifier != newTrack.sourceBundleIdentifier
        {
            AppLog.media.info(
                "media source state=\(newTrack.playbackState.rawValue, privacy: .public) source=\(newTrack.sourceName, privacy: .public) bundle=\(newTrack.sourceBundleIdentifier ?? "nil", privacy: .public)"
            )
        }

        track = newTrack
        if previous.artworkData != newTrack.artworkData {
            refreshArtwork(newTrack.artworkData)
        }
        return switchDetector.update(from: previous, to: newTrack)
    }

    func updateSources(_ newSources: [MediaTrack]) {
        if sources != newSources {
            sources = newSources
        }
        // Forget the pick once that app has quit.
        if let pinnedSource,
           !newSources.contains(where: { MediaSourceSelection.key(of: $0) == pinnedSource }),
           !NSWorkspace.shared.runningApplications.contains(where: { $0.bundleIdentifier == pinnedSource }) {
            self.pinnedSource = nil
        }
    }

    func pinSource(_ key: String?) {
        guard pinnedSource != key else { return }
        pinnedSource = key
    }

    /// The source shown now, by key.
    var currentSourceKey: String {
        MediaSourceSelection.key(of: track)
    }

    func advanceProgress(by seconds: TimeInterval) {
        guard !isScrubbing else { return }
        guard
            track.playbackState == .playing,
            track.duration > 0,
            track.position < track.duration
        else {
            return
        }

        track.position = min(track.duration, track.position + max(0, seconds))
    }

    func previewPosition(_ position: TimeInterval) {
        guard track.duration > 0 else { return }
        let target = MediaSeekPlanner.targetPosition(
            progress: position / track.duration,
            duration: track.duration
        )
        guard track.position != target else { return }
        track.position = target
    }

    /// Starts waiting for the lyrics of another song; the last song's lines
    /// go at once so they never show over the new one.
    func beginLyrics(forKey key: String?) {
        lyricsKey = key
        if lyrics != nil {
            lyrics = nil
        }
    }

    /// Lyrics for a song that is no longer playing are dropped.
    func applyLyrics(_ lyrics: Lyrics?, forKey key: String) {
        guard key == lyricsKey, self.lyrics != lyrics else { return }
        self.lyrics = lyrics
    }

    func clearLyrics() {
        lyricsKey = nil
        if lyrics != nil {
            lyrics = nil
        }
    }

    func setScrubbing(_ scrubbing: Bool) {
        guard isScrubbing != scrubbing else { return }
        isScrubbing = scrubbing
    }

    func updateAudioLevel(_ snapshot: AudioLevelSnapshot) {
        guard audioLevel != snapshot else { return }
        audioLevel = snapshot
    }

    func updateSystemVolume(_ snapshot: SystemVolumeSnapshot) {
        guard systemVolume != snapshot else { return }
        systemVolume = snapshot
    }

    @discardableResult
    func openSourceApplication() -> Bool {
        MediaSourceApplicationResolver.open(track: track)
    }

    private func refreshArtwork(_ artworkData: Data?) {
        artworkGeneration += 1
        let generation = artworkGeneration
        guard let artworkData else {
            let delay = artworkClearDelay
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: delay)
                guard let self, self.artworkGeneration == generation else { return }
                self.artworkImage = nil
                if self.accent != nil {
                    self.accent = nil
                }
            }
            return
        }

        artworkImage = NSImage(data: artworkData)

        DispatchQueue.global(qos: .utility).async { [weak self] in
            let accent = ArtworkAccentExtractor.accent(from: artworkData)
            Task { @MainActor in
                guard let self, self.artworkGeneration == generation else { return }
                self.accent = accent
            }
        }
    }
}
