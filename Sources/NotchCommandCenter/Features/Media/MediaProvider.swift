import AppKit
import Foundation
import NotchCommandCenterCore

enum MediaAction {
    case playPause
    case previous
    case next
    case seek(to: TimeInterval)
}

protocol MediaProvider {
    func currentTrack() -> MediaTrack
    func perform(_ action: MediaAction)
}

final class NowPlayingMediaProvider: MediaProvider, @unchecked Sendable {
    private let system = SystemNowPlayingProvider()
    private let netease = NeteaseMusicMediaProvider()
    private let spotify = ScriptedMediaProvider(appName: "Spotify", bundleIdentifier: "com.spotify.client")
    private let music = ScriptedMediaProvider(appName: "Music", bundleIdentifier: "com.apple.Music")
    private let playbackNotifications = MediaPlaybackNotificationObserver()
    private let audioOutput = AudioOutputProcessDetector()

    func currentTrack() -> MediaTrack {
        currentTrack(preference: .automatic)
    }

    func currentTrack(preference: MediaProviderPreference) -> MediaTrack {
        currentState(preference: preference, pinnedSource: nil).track
    }

    /// The track to show and every app that could be shown instead. With a
    /// pinned source (picked by the user) that app is shown while it is
    /// still playing or paused.
    func currentState(preference: MediaProviderPreference, pinnedSource: String?) -> (track: MediaTrack, sources: [MediaTrack]) {
        guard preference == .automatic else {
            return (scriptedTrack(preference: preference), [])
        }

        let systemTrack = system.currentTrack()
        let (players, untitledPlaying) = system.players()
        let playerKeys = Set(players.map(MediaSourceSelection.key(of:)))
        let audible = audioOutput.snapshot()
        let systemAvailable = systemTrack.playbackState != .unavailable
        // Some players (NetEase, web players) publish without naming their
        // app; match the song to its app so the card can open and control it.
        let shownSystem = systemAvailable ? attributed(systemTrack, players: players, audible: audible.all) : systemTrack
        let systemKey = systemAvailable ? MediaSourceSelection.key(of: shownSystem) : nil

        let scripted = [music, spotify]
            .filter { $0.isRunning && $0.bundleIdentifier != systemKey }
            .map { $0.currentTrack() }
        // NetEase's history says what it played last, not whether it is
        // playing, so trust it only while it is actually making sound.
        let neteaseKey = NeteaseMusicMediaProvider.bundleIdentifier
        let neteaseIsAudible = audible.all.contains { MediaSourceSelection.key(of: $0) == neteaseKey }
        let usesHistory = !playerKeys.contains(neteaseKey)
            && (!systemAvailable || (neteaseIsAudible && systemKey != neteaseKey))

        return MediaSourceSelection.resolve(
            system: shownSystem,
            players: players,
            untitledPlaying: untitledPlaying,
            scripted: scripted,
            history: usesHistory ? netease.currentTrack() : nil,
            audible: audible.all,
            preferredAudible: audible.preferred,
            pinned: pinnedSource
        )
    }

    private let attributionLock = NSLock()
    private var lastAttributed: MediaTrack?

    private func attributed(_ track: MediaTrack, players: [MediaTrack], audible: [MediaTrack]) -> MediaTrack {
        attributionLock.lock()
        let remembered = lastAttributed
        attributionLock.unlock()
        let netease = netease
        let named = AudioOutputSourcePolicy.attributingUnknownSource(
            of: track,
            // NetEase's last played song, however long ago: paused for a
            // while is still the same song.
            knownPlayers: players + (netease.isRunning ? [netease.lastPlayedTrack()].compactMap { $0 } : []),
            remembered: remembered,
            audible: audible
        )
        // Remember any song whose app is known, including when Now Playing
        // itself named it, for the reads where it does not.
        if !AudioOutputSourcePolicy.isUnattributed(named) {
            attributionLock.lock()
            lastAttributed = named
            attributionLock.unlock()
        }
        return named
    }

    func perform(_ action: MediaAction) {
        perform(action, preference: .automatic)
    }

    func perform(_ action: MediaAction, preference: MediaProviderPreference, source: String? = nil) {
        // A scripted player picked by the user, while something else holds
        // Now Playing, is driven directly.
        if preference == .automatic, let source {
            for player in [music, spotify] where player.bundleIdentifier == source && player.isRunning {
                if system.currentTrack().sourceBundleIdentifier != source {
                    player.perform(action)
                    return
                }
            }
        }
        // Another app may have taken Now Playing since the page was drawn, and
        // would get the command instead. macOS offers no way to address one
        // app: even the calls that name a client go to the holder.
        if preference == .automatic, let source {
            let target = currentState(preference: preference, pinnedSource: source).track
            if MediaSourceSelection.key(of: target) == source, !target.isControllable { return }
        }
        if preference == .automatic {
            let systemTrack = system.currentTrack()
            if systemTrack.playbackState != .unavailable, system.perform(action) {
                return
            }

            let neteaseTrack = netease.currentTrack()
            if neteaseTrack.playbackState != .unavailable {
                _ = system.perform(action)
                return
            }
        }

        performScripted(action, preference: preference)
    }

    /// Tells the provider whether the media page is on screen.
    func setMediaPageVisible(_ isVisible: Bool) {
        system.setMediaPageVisible(isVisible)
    }

    func startSystemPlaybackMonitoring(onChange: @escaping @Sendable () -> Void) {
        system.startMonitoring(onChange: onChange)
        playbackNotifications.startMonitoring(onChange: onChange)
    }

    func stopSystemPlaybackMonitoring() {
        system.stopMonitoring()
        playbackNotifications.stopMonitoring()
    }

    private func scriptedTrack(preference: MediaProviderPreference) -> MediaTrack {
        MediaProviderSelection.choose(
            preference: preference,
            spotify: spotify.currentTrack(),
            music: music.currentTrack()
        )
    }

    private func performScripted(_ action: MediaAction, preference: MediaProviderPreference) {
        let current = currentTrack(preference: preference)
        if current.sourceName == "Spotify" {
            spotify.perform(action)
        } else {
            music.perform(action)
        }
    }
}

private final class MediaPlaybackNotificationObserver: @unchecked Sendable {
    private let lock = NSLock()
    private var tokens: [NSObjectProtocol] = []
    private var onChange: (@Sendable () -> Void)?

    deinit {
        stopMonitoring()
    }

    func startMonitoring(onChange: @escaping @Sendable () -> Void) {
        lock.lock()
        self.onChange = onChange
        if !tokens.isEmpty {
            lock.unlock()
            return
        }
        lock.unlock()

        let center = DistributedNotificationCenter.default()
        let newTokens = MediaPlaybackNotificationPolicy.distributedNotificationNames.map { rawName in
            center.addObserver(forName: Notification.Name(rawName), object: nil, queue: .main) { [weak self] notification in
                guard MediaPlaybackNotificationPolicy.shouldRefreshMedia(for: notification.name.rawValue) else { return }
                self?.emitChange()
            }
        }

        lock.lock()
        tokens = newTokens
        lock.unlock()
    }

    func stopMonitoring() {
        lock.lock()
        let currentTokens = tokens
        tokens = []
        onChange = nil
        lock.unlock()

        let center = DistributedNotificationCenter.default()
        currentTokens.forEach { center.removeObserver($0) }
    }

    private func emitChange() {
        lock.lock()
        let callback = onChange
        lock.unlock()
        callback?()
    }
}

enum SystemNowPlayingTrackSelection {
    static func preferredTrack(
        direct: MediaTrack,
        streamed: MediaTrack?,
        helper: () -> MediaTrack?
    ) -> MediaTrack {
        if let streamed {
            return streamed
        }
        return preferredTrack(direct: direct, helper: helper)
    }

    static func preferredTrack(direct: MediaTrack, helper: () -> MediaTrack?) -> MediaTrack {
        if direct.playbackState != .unavailable {
            return direct
        }
        return helper() ?? .unavailable
    }
}

struct NowPlayingApplicationSnapshot: Equatable {
    var displayName: String
    var bundleIdentifier: String?
    var isPlaying: Bool?

    var isInformativeSource: Bool {
        let displayName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let bundleIdentifier = bundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard displayName.caseInsensitiveCompare("System") != .orderedSame else { return false }
        return !displayName.isEmpty || !bundleIdentifier.isEmpty
    }
}

enum SystemNowPlayingTrackFactory {
    static func track(
        title: String?,
        artist: String?,
        album: String?,
        duration: TimeInterval,
        position: TimeInterval,
        playbackRate: Double,
        sourceName: String?,
        sourceBundleIdentifier: String?,
        artworkData: Data?,
        application: NowPlayingApplicationSnapshot?
    ) -> MediaTrack {
        let trimmedTitle = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let applicationTitle = application?.displayName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let resolvedTitle = trimmedTitle.isEmpty ? applicationTitle : trimmedTitle
        guard !resolvedTitle.isEmpty else { return .unavailable }

        let hasTrackTitle = !trimmedTitle.isEmpty
        // MediaRemote can leave the last non-zero playback rate in the metadata
        // after an app pauses. When the application snapshot is available, its
        // explicit state is authoritative; the rate is only a fallback when it
        // is not available.
        let isPlaying = application?.isPlaying ?? (playbackRate > 0)
        guard hasTrackTitle || isPlaying else { return .unavailable }

        let trimmedSourceName = sourceName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let resolvedSourceName = !applicationTitle.isEmpty
            ? applicationTitle
            : (!trimmedSourceName.isEmpty ? trimmedSourceName : "System")
        let trimmedBundleIdentifier = sourceBundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines)
        let applicationBundleIdentifier = application?.bundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedBundleIdentifier = applicationBundleIdentifier?.isEmpty == false
            ? applicationBundleIdentifier
            : trimmedBundleIdentifier

        return MediaTrack(
            title: resolvedTitle,
            artist: artist ?? "",
            album: album ?? "",
            duration: duration,
            position: position,
            playbackState: isPlaying ? .playing : .paused,
            sourceName: resolvedSourceName,
            sourceBundleIdentifier: resolvedBundleIdentifier?.isEmpty == false ? resolvedBundleIdentifier : nil,
            artworkData: artworkData
        )
    }
}

private final class SystemNowPlayingProvider: @unchecked Sendable {
    private typealias NowPlayingInfoCallback = @convention(block) (CFDictionary?) -> Void
    private typealias NowPlayingApplicationPIDCallback = @convention(block) (Int32) -> Void
    private typealias NowPlayingApplicationIsPlayingCallback = @convention(block) (Bool) -> Void
    private typealias NowPlayingClientCallback = @convention(block) (AnyObject?) -> Void
    private typealias MRGetNowPlayingInfoFunction = @convention(c) (DispatchQueue, @escaping NowPlayingInfoCallback) -> Void
    private typealias MRGetNowPlayingApplicationPIDFunction = @convention(c) (DispatchQueue, @escaping NowPlayingApplicationPIDCallback) -> Void
    private typealias MRGetNowPlayingApplicationIsPlayingFunction = @convention(c) (DispatchQueue, @escaping NowPlayingApplicationIsPlayingCallback) -> Void
    private typealias MRGetNowPlayingClientFunction = @convention(c) (DispatchQueue, @escaping NowPlayingClientCallback) -> Void
    private typealias MRNowPlayingClientStringFunction = @convention(c) (AnyObject?) -> Unmanaged<CFString>?
    private typealias MRRegisterForNowPlayingNotificationsFunction = @convention(c) (DispatchQueue) -> Void
    // Match Atoll's MediaRemote ABI exactly. The private API takes an NSInteger
    // command and an Objective-C object, not a 32-bit command plus CFDictionary.
    private typealias MRSendCommandFunction = @convention(c) (Int, AnyObject?) -> Void
    private typealias MRSetElapsedTimeFunction = @convention(c) (Double) -> Void

    private struct MediaRemoteClient {
        var getNowPlayingInfo: MRGetNowPlayingInfoFunction?
        var getNowPlayingApplicationPID: MRGetNowPlayingApplicationPIDFunction?
        var getNowPlayingApplicationIsPlaying: MRGetNowPlayingApplicationIsPlayingFunction?
        var getNowPlayingClient: MRGetNowPlayingClientFunction?
        var getNowPlayingClientBundleIdentifier: MRNowPlayingClientStringFunction?
        var getNowPlayingClientDisplayName: MRNowPlayingClientStringFunction?
        var registerForNowPlayingNotifications: MRRegisterForNowPlayingNotificationsFunction?
        var sendCommand: MRSendCommandFunction?
        var setElapsedTime: MRSetElapsedTimeFunction?
        var constants: [String: String] = [:]

        var canReadNowPlaying: Bool {
            getNowPlayingInfo != nil
        }

        static func load() -> MediaRemoteClient {
            let frameworkURL = URL(fileURLWithPath: "/System/Library/PrivateFrameworks/MediaRemote.framework")
            guard let bundle = CFBundleCreate(kCFAllocatorDefault, frameworkURL as CFURL) else {
                return MediaRemoteClient()
            }

            CFBundleLoadExecutable(bundle)

            return MediaRemoteClient(
                getNowPlayingInfo: function(
                    named: "MRMediaRemoteGetNowPlayingInfo",
                    in: bundle,
                    as: MRGetNowPlayingInfoFunction.self
                ),
                getNowPlayingApplicationPID: function(
                    named: "MRMediaRemoteGetNowPlayingApplicationPID",
                    in: bundle,
                    as: MRGetNowPlayingApplicationPIDFunction.self
                ),
                getNowPlayingApplicationIsPlaying: function(
                    named: "MRMediaRemoteGetNowPlayingApplicationIsPlaying",
                    in: bundle,
                    as: MRGetNowPlayingApplicationIsPlayingFunction.self
                ),
                getNowPlayingClient: function(
                    named: "MRMediaRemoteGetNowPlayingClient",
                    in: bundle,
                    as: MRGetNowPlayingClientFunction.self
                ),
                getNowPlayingClientBundleIdentifier: function(
                    named: "MRNowPlayingClientGetBundleIdentifier",
                    in: bundle,
                    as: MRNowPlayingClientStringFunction.self
                ),
                getNowPlayingClientDisplayName: function(
                    named: "MRNowPlayingClientGetDisplayName",
                    in: bundle,
                    as: MRNowPlayingClientStringFunction.self
                ),
                registerForNowPlayingNotifications: function(
                    named: "MRMediaRemoteRegisterForNowPlayingNotifications",
                    in: bundle,
                    as: MRRegisterForNowPlayingNotificationsFunction.self
                ),
                sendCommand: function(
                    named: "MRMediaRemoteSendCommand",
                    in: bundle,
                    as: MRSendCommandFunction.self
                ),
                setElapsedTime: function(
                    named: "MRMediaRemoteSetElapsedTime",
                    in: bundle,
                    as: MRSetElapsedTimeFunction.self
                ),
                constants: constants(in: bundle)
            )
        }

        private static func function<T>(named name: String, in bundle: CFBundle, as type: T.Type) -> T? {
            guard let pointer = CFBundleGetFunctionPointerForName(bundle, name as CFString) else {
                return nil
            }
            return unsafeBitCast(pointer, to: type)
        }

        private static func constants(in bundle: CFBundle) -> [String: String] {
            Dictionary(
                uniqueKeysWithValues: constantSymbols.compactMap { symbol in
                    guard let value = stringConstant(named: symbol, in: bundle) else { return nil }
                    return (symbol, value)
                }
            )
        }

        private static func stringConstant(named name: String, in bundle: CFBundle) -> String? {
            guard let pointer = CFBundleGetDataPointerForName(bundle, name as CFString) else {
                return nil
            }

            let value = pointer.assumingMemoryBound(to: CFString.self).pointee
            return value as String
        }

        func candidates(symbols: [String], fallback: [String] = []) -> [String] {
            var seen = Set<String>()
            return (symbols.compactMap { constants[$0] } + symbols + fallback).filter { value in
                guard !value.isEmpty, !seen.contains(value) else { return false }
                seen.insert(value)
                return true
            }
        }
    }

    private static let constantSymbols = [
        "kMRMediaRemoteNowPlayingInfoDidChangeNotification",
        "kMRMediaRemoteNowPlayingApplicationDidChangeNotification",
        "kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification",
        "kMRMediaRemoteNowPlayingApplicationPlaybackStateDidChangeNotification",
        "kMRMediaRemoteNowPlayingInfoTitle",
        "kMRMediaRemoteNowPlayingInfoArtist",
        "kMRMediaRemoteNowPlayingInfoAlbum",
        "kMRMediaRemoteNowPlayingInfoDuration",
        "kMRMediaRemoteNowPlayingInfoElapsedTime",
        "kMRMediaRemoteNowPlayingInfoPlaybackRate",
        "kMRMediaRemoteNowPlayingInfoTimestamp",
        "kMRMediaRemoteNowPlayingInfoArtworkData",
        "kMRMediaRemoteNowPlayingInfoClientBundleIdentifier",
        "kMRMediaRemoteNowPlayingInfoParentApplicationBundleIdentifier",
        "kMRMediaRemoteNowPlayingInfoBundleIdentifier",
        "kMRMediaRemoteNowPlayingInfoClientDisplayName",
        "kMRMediaRemoteNowPlayingInfoDisplayName"
    ]

    private static let notificationSymbols = [
        "kMRMediaRemoteNowPlayingInfoDidChangeNotification",
        "kMRMediaRemoteNowPlayingApplicationDidChangeNotification",
        "kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification",
        "kMRMediaRemoteNowPlayingApplicationPlaybackStateDidChangeNotification"
    ]

    private static let titleSymbols = [
        "kMRMediaRemoteNowPlayingInfoTitle"
    ]

    private static let artistSymbols = [
        "kMRMediaRemoteNowPlayingInfoArtist"
    ]

    private static let albumSymbols = [
        "kMRMediaRemoteNowPlayingInfoAlbum"
    ]

    private static let durationSymbols = [
        "kMRMediaRemoteNowPlayingInfoDuration"
    ]

    private static let elapsedSymbols = [
        "kMRMediaRemoteNowPlayingInfoElapsedTime"
    ]

    private static let playbackRateSymbols = [
        "kMRMediaRemoteNowPlayingInfoPlaybackRate"
    ]

    private static let timestampSymbols = [
        "kMRMediaRemoteNowPlayingInfoTimestamp"
    ]

    private static let artworkDataSymbols = [
        "kMRMediaRemoteNowPlayingInfoArtworkData"
    ]

    private static let bundleIdentifierSymbols = [
        "kMRMediaRemoteNowPlayingInfoClientBundleIdentifier",
        "kMRMediaRemoteNowPlayingInfoParentApplicationBundleIdentifier",
        "kMRMediaRemoteNowPlayingInfoBundleIdentifier"
    ]

    private static let displayNameSymbols = [
        "kMRMediaRemoteNowPlayingInfoClientDisplayName",
        "kMRMediaRemoteNowPlayingInfoDisplayName"
    ]

    private let helper = MediaRemoteHelperClient()
    private lazy var client = MediaRemoteClient.load()
    private let callbackQueue = DispatchQueue(label: "notch-command-center.media-remote.callback", qos: .utility)
    private let monitorLock = NSLock()
    private let browserSourceLock = NSLock()
    private var notificationTokens: [NSObjectProtocol] = []
    private var onChange: (@Sendable () -> Void)?
    private var cachedBrowserSourceTitle: String?
    private var cachedBrowserSourceSnapshot: NowPlayingApplicationSnapshot?
    private var cachedBrowserSourceDate = Date.distantPast

    deinit {
        stopMonitoring()
    }

    func setMediaPageVisible(_ isVisible: Bool) {
        helper.isWatched = isVisible
    }

    func currentTrack() -> MediaTrack {
        if let streamedTrack = helper.latestStreamTrack(maxAge: 2) {
            return streamedTrack
        }

        let directTrack = directCurrentTrack()
        return SystemNowPlayingTrackSelection.preferredTrack(
            direct: directTrack,
            streamed: nil
        ) { [helper] in
            helper.isAvailable ? helper.currentTrack() : nil
        }
    }

    private func directCurrentTrack() -> MediaTrack {
        guard let getNowPlayingInfo = client.getNowPlayingInfo, client.canReadNowPlaying else {
            return .unavailable
        }

        let application = nowPlayingSourceSnapshot()
        let semaphore = DispatchSemaphore(value: 0)
        let resultLock = NSLock()
        var resultInfo: CFDictionary?

        let callback: NowPlayingInfoCallback = { info in
            resultLock.lock()
            resultInfo = info
            resultLock.unlock()
            semaphore.signal()
        }

        getNowPlayingInfo(callbackQueue, callback)

        guard semaphore.wait(timeout: .now() + 0.45) == .success else {
            return .unavailable
        }

        resultLock.lock()
        let info = resultInfo
        resultLock.unlock()
        return track(from: info, application: application)
    }

    private func nowPlayingSourceSnapshot() -> NowPlayingApplicationSnapshot? {
        nowPlayingApplicationSnapshot() ?? nowPlayingClientSnapshot()
    }

    private func nowPlayingApplicationSnapshot() -> NowPlayingApplicationSnapshot? {
        guard let processIdentifier = nowPlayingApplicationPID(),
              let application = NSRunningApplication(processIdentifier: processIdentifier)
        else { return nil }

        let bundleIdentifier = application.bundleIdentifier
        let displayName = application.localizedName
            ?? bundleIdentifier.flatMap(MediaSourceApplicationResolver.displayName(bundleIdentifier:))
            ?? bundleIdentifier
            ?? ""
        let trimmedDisplayName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedDisplayName.isEmpty else { return nil }

        return NowPlayingApplicationSnapshot(
            displayName: trimmedDisplayName,
            bundleIdentifier: bundleIdentifier,
            isPlaying: nowPlayingApplicationIsPlaying()
        )
    }

    private func nowPlayingClientSnapshot() -> NowPlayingApplicationSnapshot? {
        guard
            let getNowPlayingClient = client.getNowPlayingClient,
            let getBundleIdentifier = client.getNowPlayingClientBundleIdentifier,
            let getDisplayName = client.getNowPlayingClientDisplayName
        else {
            return nil
        }

        let semaphore = DispatchSemaphore(value: 0)
        let lock = NSLock()
        var result: AnyObject?
        getNowPlayingClient(callbackQueue) { nowPlayingClient in
            lock.lock()
            result = nowPlayingClient
            lock.unlock()
            semaphore.signal()
        }

        guard semaphore.wait(timeout: .now() + 0.25) == .success else { return nil }
        lock.lock()
        let nowPlayingClient = result
        lock.unlock()
        guard let nowPlayingClient else { return nil }

        let bundleIdentifier = getBundleIdentifier(nowPlayingClient)?
            .takeUnretainedValue() as String?
        let displayName = getDisplayName(nowPlayingClient)?
            .takeUnretainedValue() as String?
            ?? bundleIdentifier.flatMap(MediaSourceApplicationResolver.displayName(bundleIdentifier:))
            ?? bundleIdentifier
            ?? ""
        let trimmedDisplayName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedDisplayName.isEmpty else { return nil }

        return NowPlayingApplicationSnapshot(
            displayName: trimmedDisplayName,
            bundleIdentifier: bundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines),
            isPlaying: nowPlayingApplicationIsPlaying()
        )
    }

    private func nowPlayingApplicationPID() -> Int32? {
        guard let getNowPlayingApplicationPID = client.getNowPlayingApplicationPID else { return nil }

        let semaphore = DispatchSemaphore(value: 0)
        let lock = NSLock()
        var result: Int32?
        getNowPlayingApplicationPID(callbackQueue) { processIdentifier in
            lock.lock()
            result = processIdentifier > 0 ? processIdentifier : nil
            lock.unlock()
            semaphore.signal()
        }

        guard semaphore.wait(timeout: .now() + 0.25) == .success else { return nil }
        lock.lock()
        let processIdentifier = result
        lock.unlock()
        return processIdentifier
    }

    private func nowPlayingApplicationIsPlaying() -> Bool? {
        guard let getNowPlayingApplicationIsPlaying = client.getNowPlayingApplicationIsPlaying else { return nil }

        let semaphore = DispatchSemaphore(value: 0)
        let lock = NSLock()
        var result: Bool?
        getNowPlayingApplicationIsPlaying(callbackQueue) { isPlaying in
            lock.lock()
            result = isPlaying
            lock.unlock()
            semaphore.signal()
        }

        guard semaphore.wait(timeout: .now() + 0.25) == .success else { return nil }
        lock.lock()
        let isPlaying = result
        lock.unlock()
        return isPlaying
    }

    @discardableResult
    func perform(_ action: MediaAction) -> Bool {
        if case .seek(let target) = action {
            guard let setElapsedTime = client.setElapsedTime, target.isFinite else {
                return false
            }
            setElapsedTime(max(0, target))
            return true
        }

        guard let command = commandID(for: action) else { return false }
        // Use the same in-process MediaRemote call as Atoll. The helper process
        // is useful for reading/streaming metadata, but its boolean result only
        // confirms that the symbol was called; it cannot confirm that the
        // target player accepted the command.
        if let sendCommand = client.sendCommand {
            sendCommand(Int(command), nil)
            helper.invalidateStreamedTrack()
            return true
        }

        if helper.isAvailable {
            let didSend = helper.perform(commandID: command)
            if didSend {
                helper.invalidateStreamedTrack()
            }
            return didSend
        }

        return false
    }

    /// Every app that published a song, and those playing without a title.
    func players() -> (tracks: [MediaTrack], untitledPlaying: Set<String>) {
        helper.players()
    }

    private func commandID(for action: MediaAction) -> Int32? {
        switch action {
        case .playPause:
            return 2
        case .next:
            return 4
        case .previous:
            return 5
        case .seek:
            return nil
        }
    }

    func startMonitoring(onChange: @escaping @Sendable () -> Void) {
        helper.startMonitoring(onChange: onChange)

        guard client.canReadNowPlaying else { return }

        monitorLock.lock()
        self.onChange = onChange
        if !notificationTokens.isEmpty {
            monitorLock.unlock()
            return
        }
        monitorLock.unlock()

        client.registerForNowPlayingNotifications?(DispatchQueue.main)

        let names = client.candidates(
            symbols: Self.notificationSymbols,
            fallback: [
                "kMRMediaRemoteNowPlayingInfoDidChangeNotification",
                "kMRMediaRemoteNowPlayingApplicationDidChangeNotification",
                "kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification",
                "kMRMediaRemoteNowPlayingApplicationPlaybackStateDidChangeNotification"
            ]
        ).map { Notification.Name($0) }

        let tokens = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.emitChange()
            }
        }

        monitorLock.lock()
        notificationTokens = tokens
        monitorLock.unlock()
    }

    func stopMonitoring() {
        helper.stopMonitoring()

        monitorLock.lock()
        let tokens = notificationTokens
        notificationTokens = []
        onChange = nil
        monitorLock.unlock()

        for token in tokens {
            NotificationCenter.default.removeObserver(token)
        }
    }

    private func emitChange() {
        monitorLock.lock()
        let callback = onChange
        monitorLock.unlock()
        callback?()
    }

    private func track(from info: CFDictionary?, application: NowPlayingApplicationSnapshot?) -> MediaTrack {
        guard let dictionary = info as NSDictionary? else { return .unavailable }

        let title = Self.stringValue(
            in: dictionary,
            keys: client.candidates(symbols: Self.titleSymbols, fallback: ["title"])
        )
        let artist = Self.stringValue(
            in: dictionary,
            keys: client.candidates(symbols: Self.artistSymbols, fallback: ["artist"])
        ) ?? ""
        let album = Self.stringValue(
            in: dictionary,
            keys: client.candidates(symbols: Self.albumSymbols, fallback: ["album"])
        ) ?? ""
        let duration = Self.doubleValue(
            in: dictionary,
            keys: client.candidates(symbols: Self.durationSymbols, fallback: ["duration"])
        ) ?? 0
        let rate = Self.doubleValue(
            in: dictionary,
            keys: client.candidates(symbols: Self.playbackRateSymbols, fallback: ["playbackRate"])
        ) ?? 0
        var position = Self.doubleValue(
            in: dictionary,
            keys: client.candidates(symbols: Self.elapsedSymbols, fallback: ["elapsedTime"])
        ) ?? 0

        if
            rate > 0,
            let timestamp = Self.dateValue(
                in: dictionary,
                keys: client.candidates(symbols: Self.timestampSymbols, fallback: ["timestamp"])
            )
        {
            position += Date().timeIntervalSince(timestamp) * rate
        }

        let resolvedApplication = informativeApplication(application)
            ?? browserSourceSnapshot(title: title, playbackRate: rate)

        return SystemNowPlayingTrackFactory.track(
            title: title,
            artist: artist,
            album: album,
            duration: duration,
            position: position,
            playbackRate: rate,
            sourceName: sourceName(from: dictionary, application: resolvedApplication),
            sourceBundleIdentifier: sourceBundleIdentifier(from: dictionary, application: resolvedApplication),
            artworkData: Self.dataValue(
                in: dictionary,
                keys: client.candidates(symbols: Self.artworkDataSymbols, fallback: ["artworkData"])
            ),
            application: resolvedApplication
        )
    }

    private func browserSourceSnapshot(title: String?, playbackRate: Double) -> NowPlayingApplicationSnapshot? {
        let trimmedTitle = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !trimmedTitle.isEmpty else { return nil }

        let now = Date()
        browserSourceLock.lock()
        if cachedBrowserSourceTitle == trimmedTitle, now.timeIntervalSince(cachedBrowserSourceDate) < 3 {
            let cached = cachedBrowserSourceSnapshot
            browserSourceLock.unlock()
            return cached
        }
        browserSourceLock.unlock()

        let snapshot = BrowserNowPlayingSourceResolver.chromeSnapshot(
            for: trimmedTitle,
            isPlaying: playbackRate > 0
        )

        browserSourceLock.lock()
        cachedBrowserSourceTitle = trimmedTitle
        cachedBrowserSourceSnapshot = snapshot
        cachedBrowserSourceDate = now
        browserSourceLock.unlock()

        return snapshot
    }

    private func informativeApplication(_ application: NowPlayingApplicationSnapshot?) -> NowPlayingApplicationSnapshot? {
        guard let application, application.isInformativeSource else { return nil }
        return application
    }

    private func sourceBundleIdentifier(from dictionary: NSDictionary, application: NowPlayingApplicationSnapshot?) -> String? {
        let applicationBundleIdentifier = application?.bundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines)
        if applicationBundleIdentifier?.isEmpty == false {
            return applicationBundleIdentifier
        }

        return Self.stringValue(
            in: dictionary,
            keys: client.candidates(
                symbols: Self.bundleIdentifierSymbols,
                fallback: ["bundleIdentifier", "parentApplicationBundleIdentifier", "sourceBundleIdentifier"]
            )
        )
    }

    private func sourceName(from dictionary: NSDictionary, application: NowPlayingApplicationSnapshot?) -> String {
        if let application {
            return application.displayName
        }

        if
            let displayName = Self.stringValue(
                in: dictionary,
                keys: client.candidates(symbols: Self.displayNameSymbols, fallback: ["displayName"])
            ),
            !displayName.isEmpty
        {
            return displayName
        }

        if
            let bundleIdentifier = sourceBundleIdentifier(from: dictionary, application: application)
        {
            return MediaSourceApplicationResolver.displayName(bundleIdentifier: bundleIdentifier) ?? bundleIdentifier
        }

        return "System"
    }

    private static func stringValue(in dictionary: NSDictionary, keys: [String]) -> String? {
        for key in keys {
            if let value = dictionary[key] as? String {
                return value.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            if let value = dictionary[key] as? NSString {
                return value.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        return nil
    }

    private static func doubleValue(in dictionary: NSDictionary, keys: [String]) -> Double? {
        for key in keys {
            if let value = dictionary[key] as? Double {
                return value
            }
            if let value = dictionary[key] as? NSNumber {
                return value.doubleValue
            }
            if let value = dictionary[key] as? String, let double = Double(value) {
                return double
            }
        }
        return nil
    }

    private static func dateValue(in dictionary: NSDictionary, keys: [String]) -> Date? {
        for key in keys {
            if let date = dictionary[key] as? Date {
                return date
            }
        }
        return nil
    }

    private static func dataValue(in dictionary: NSDictionary, keys: [String]) -> Data? {
        for key in keys {
            if let data = dictionary[key] as? Data, !data.isEmpty {
                return data
            }
            if let data = dictionary[key] as? NSData, data.length > 0 {
                return data as Data
            }
        }
        return nil
    }
}

private struct NowPlayingPayload: Decodable {
    var available: Bool
    var title: String?
    var artist: String?
    var album: String?
    var duration: Double?
    var position: Double?
    var playbackRate: Double?
    var playing: Bool?
    var sourceName: String?
    var sourceBundleIdentifier: String?
    var parentApplicationBundleIdentifier: String?
    var artworkDataBase64: String?
}

/// Every app registered as playing media, from one line of the adapter's
/// stream. Now Playing itself is only ever one of them.
struct MediaRemotePlayerList {
    private struct Payload: Decodable {
        var clients: [NowPlayingPayload]
    }

    private let readTracks: [MediaTrack]
    let untitledPlaying: Set<String>
    let receivedAt: Date

    init?(line: String, receivedAt: Date) {
        guard let payload = try? JSONDecoder().decode(Payload.self, from: Data(line.utf8)) else { return nil }
        var tracks: [MediaTrack] = []
        var untitled = Set<String>()
        for client in payload.clients {
            // A browser's media lives in a helper; its parent is the app.
            let bundleIdentifier = [client.parentApplicationBundleIdentifier, client.sourceBundleIdentifier]
                .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                .first { !$0.isEmpty }
            guard let bundleIdentifier else { continue }
            let title = client.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let isPlaying = client.playing == true
            guard !title.isEmpty else {
                if isPlaying { untitled.insert(bundleIdentifier) }
                continue
            }
            tracks.append(MediaTrack(
                title: title,
                artist: client.artist ?? "",
                album: client.album ?? "",
                duration: client.duration ?? 0,
                position: client.position ?? 0,
                playbackState: isPlaying ? .playing : .paused,
                sourceName: MediaSourceApplicationResolver.displayName(bundleIdentifier: bundleIdentifier)
                    ?? client.sourceName ?? bundleIdentifier,
                sourceBundleIdentifier: bundleIdentifier,
                artworkData: client.artworkDataBase64.flatMap { Data(base64Encoded: $0) }
            ))
        }
        self.readTracks = tracks
        self.untitledPlaying = untitled
        self.receivedAt = receivedAt
    }

    func tracks(at now: Date) -> [MediaTrack] {
        readTracks.map { MediaHelperFallbackPolicy.projected($0, cachedAt: receivedAt, now: now) }
    }
}

private final class MediaRemoteHelperClient: @unchecked Sendable {
    private static let pythonScript = """
    import ctypes
    import json
    import sys

    adapter_path = sys.argv[1]
    command = sys.argv[2] if len(sys.argv) > 2 else "get"
    lib = ctypes.CDLL(adapter_path)

    if command == "get":
        lib.notch_media_remote_get_json.restype = ctypes.c_void_p
        lib.notch_media_remote_free.argtypes = [ctypes.c_void_p]
        pointer = lib.notch_media_remote_get_json()
        try:
            sys.stdout.write(ctypes.string_at(pointer).decode("utf-8"))
            sys.stdout.write("\\n")
        finally:
            lib.notch_media_remote_free(pointer)
    elif command == "send":
        lib.notch_media_remote_send_command.argtypes = [ctypes.c_int]
        lib.notch_media_remote_send_command.restype = ctypes.c_int
        command_id = int(sys.argv[3])
        ok = bool(lib.notch_media_remote_send_command(command_id))
        sys.stdout.write(json.dumps({"ok": ok}))
        sys.stdout.write("\\n")
        sys.exit(0 if ok else 1)
    else:
        sys.stdout.write(json.dumps({"available": False, "error": "Invalid command"}))
        sys.stdout.write("\\n")
        sys.exit(2)
    """

    private struct CommandPayload: Decodable {
        var ok: Bool?
    }

    private let adapterURL: URL?
    private let streamLock = NSLock()
    private let browserSourceLock = NSLock()
    private let trackCacheLock = NSLock()
    private var cachedBrowserSourceTitle: String?
    private var cachedBrowserSourceSnapshot: NowPlayingApplicationSnapshot?
    private var cachedBrowserSourceDate = Date.distantPast
    private var cachedTrack: MediaTrack?
    private var cachedTrackDate = Date.distantPast
    private var streamedTrack: MediaTrack?
    private var streamedTrackDate = Date.distantPast
    private var playerList: MediaRemotePlayerList?
    private var streamProcess: Process?
    private var streamOutputPipe: Pipe?
    private var streamErrorPipe: Pipe?
    private var streamBuffer = ""
    private var streamOnChange: (@Sendable () -> Void)?

    init() {
        self.adapterURL = Self.findAdapter()
    }

    deinit {
        stopMonitoring()
    }

    var isAvailable: Bool {
        adapterURL != nil
    }

    private let watchedLock = NSLock()
    private var isWatchedStorage = false

    /// True while the media page is on screen; shortens how long a
    /// "nothing playing" answer is trusted.
    var isWatched: Bool {
        get {
            watchedLock.lock()
            defer { watchedLock.unlock() }
            return isWatchedStorage
        }
        set {
            watchedLock.lock()
            isWatchedStorage = newValue
            watchedLock.unlock()
        }
    }

    func currentTrack() -> MediaTrack? {
        let now = Date()
        trackCacheLock.lock()
        if let cachedTrack,
           now.timeIntervalSince(cachedTrackDate) < MediaHelperFallbackPolicy.cacheInterval(for: cachedTrack.playbackState, isWatched: isWatched) {
            let cachedAt = cachedTrackDate
            trackCacheLock.unlock()
            guard cachedTrack.playbackState != .unavailable else { return nil }
            return MediaHelperFallbackPolicy.projected(cachedTrack, cachedAt: cachedAt, now: now)
        }
        trackCacheLock.unlock()

        let track = readCurrentTrack()
        updateCachedTrack(track)
        return track
    }

    func latestStreamTrack(maxAge: TimeInterval) -> MediaTrack? {
        let now = Date()
        trackCacheLock.lock()
        let track = streamedTrack
        let date = streamedTrackDate
        trackCacheLock.unlock()

        guard let track, now.timeIntervalSince(date) <= max(0, maxAge) else { return nil }
        return MediaHelperFallbackPolicy.projected(track, cachedAt: date, now: now)
    }

    func invalidateStreamedTrack() {
        clearStreamedTrack()
    }

    private func readCurrentTrack() -> MediaTrack? {
        guard
            let payload = run(command: "get", decode: NowPlayingPayload.self),
            payload.available,
            let title = payload.title?.trimmingCharacters(in: .whitespacesAndNewlines),
            !title.isEmpty
        else {
            return nil
        }

        return track(from: payload, title: title)
    }

    private func track(from payload: NowPlayingPayload) -> MediaTrack? {
        guard
            payload.available,
            let title = payload.title?.trimmingCharacters(in: .whitespacesAndNewlines),
            !title.isEmpty
        else {
            return nil
        }

        return track(from: payload, title: title)
    }

    private func track(from payload: NowPlayingPayload, title: String) -> MediaTrack {
        let playbackRate = payload.playbackRate ?? 0
        let artworkData = payload.artworkDataBase64.flatMap { Data(base64Encoded: $0) }
        let sourceName = payload.sourceName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let sourceBundleIdentifier = payload.sourceBundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines)
        let parentApplicationBundleIdentifier = payload.parentApplicationBundleIdentifier?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveBundleIdentifier = parentApplicationBundleIdentifier?.isEmpty == false
            ? parentApplicationBundleIdentifier
            : sourceBundleIdentifier
        let browserSource = browserSourceSnapshot(
            title: title,
            playbackRate: playbackRate,
            sourceName: sourceName,
            sourceBundleIdentifier: effectiveBundleIdentifier
        )
        let displayName: String? = if let browserSource {
            browserSource.displayName
        } else if let sourceName, !sourceName.isEmpty, sourceName != "System" {
            sourceName
        } else if let effectiveBundleIdentifier, !effectiveBundleIdentifier.isEmpty {
            MediaSourceApplicationResolver.displayName(bundleIdentifier: effectiveBundleIdentifier)
        } else {
            nil
        }
        let resolvedSourceBundleIdentifier = browserSource?.bundleIdentifier ?? effectiveBundleIdentifier
        let isPlaying = payload.playing ?? (playbackRate > 0)

        return MediaTrack(
            title: title,
            artist: payload.artist ?? "",
            album: payload.album ?? "",
            duration: payload.duration ?? 0,
            position: payload.position ?? 0,
            playbackState: isPlaying ? .playing : .paused,
            sourceName: displayName ?? "System",
            sourceBundleIdentifier: resolvedSourceBundleIdentifier?.isEmpty == false ? resolvedSourceBundleIdentifier : nil,
            artworkData: artworkData
        )
    }

    private func updateCachedTrack(_ track: MediaTrack?) {
        trackCacheLock.lock()
        cachedTrack = track ?? .unavailable
        cachedTrackDate = Date()
        trackCacheLock.unlock()
    }

    private func browserSourceSnapshot(
        title: String,
        playbackRate: Double,
        sourceName: String?,
        sourceBundleIdentifier: String?
    ) -> NowPlayingApplicationSnapshot? {
        let hasRealSourceName = sourceName?.isEmpty == false && sourceName != "System"
        let hasRealBundleIdentifier = sourceBundleIdentifier?.isEmpty == false
        guard !hasRealSourceName, !hasRealBundleIdentifier else { return nil }

        let now = Date()
        browserSourceLock.lock()
        if cachedBrowserSourceTitle == title, now.timeIntervalSince(cachedBrowserSourceDate) < 3 {
            let cached = cachedBrowserSourceSnapshot
            browserSourceLock.unlock()
            return cached
        }
        browserSourceLock.unlock()

        let snapshot = BrowserNowPlayingSourceResolver.chromeSnapshot(
            for: title,
            isPlaying: playbackRate > 0
        )

        browserSourceLock.lock()
        cachedBrowserSourceTitle = title
        cachedBrowserSourceSnapshot = snapshot
        cachedBrowserSourceDate = now
        browserSourceLock.unlock()

        return snapshot
    }

    func perform(commandID: Int32) -> Bool {
        guard let payload = run(command: "send:\(commandID)", decode: CommandPayload.self) else {
            return false
        }
        return payload.ok == true
    }

    func players() -> (tracks: [MediaTrack], untitledPlaying: Set<String>) {
        guard let list = latestPlayerList() else { return ([], []) }
        return (list.tracks(at: Date()), list.untitledPlaying)
    }

    private func latestPlayerList() -> MediaRemotePlayerList? {
        trackCacheLock.lock()
        defer { trackCacheLock.unlock() }
        return playerList
    }

    private func setPlayerList(_ list: MediaRemotePlayerList?) {
        trackCacheLock.lock()
        playerList = list
        trackCacheLock.unlock()
    }

    func startMonitoring(onChange: @escaping @Sendable () -> Void) {
        guard let adapterURL, FileManager.default.isExecutableFile(atPath: Self.perlPath) else { return }

        streamLock.lock()
        streamOnChange = onChange
        if streamProcess != nil {
            streamLock.unlock()
            return
        }
        streamLock.unlock()

        let process = Process()
        process.executableURL = URL(fileURLWithPath: Self.perlPath)
        process.arguments = ["-e", Self.perlLoader, adapterURL.path]
        var environment = ProcessInfo.processInfo.environment
        environment["NOTCH_MEDIA_REMOTE_COMMAND"] = "stream"
        process.environment = environment

        let outputPipe = Pipe()
        let errorPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = errorPipe
        outputPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            self?.handleStreamData(handle.availableData)
        }
        errorPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty,
                  let message = String(data: data, encoding: .utf8)?
                    .trimmingCharacters(in: .whitespacesAndNewlines),
                  !message.isEmpty
            else { return }
            AppLog.media.debug("media remote stream stderr: \(message, privacy: .public)")
        }
        process.terminationHandler = { [weak self] terminatedProcess in
            self?.clearStreamProcess(terminatedProcess)
        }

        streamLock.lock()
        streamProcess = process
        streamOutputPipe = outputPipe
        streamErrorPipe = errorPipe
        streamLock.unlock()

        do {
            try process.run()
        } catch {
            clearStreamProcess(process)
            AppLog.media.debug("media remote stream failed to start: \(String(describing: error), privacy: .public)")
        }
    }

    func stopMonitoring() {
        streamLock.lock()
        let process = streamProcess
        let outputPipe = streamOutputPipe
        let errorPipe = streamErrorPipe
        streamProcess = nil
        streamOutputPipe = nil
        streamErrorPipe = nil
        streamBuffer = ""
        streamOnChange = nil
        streamLock.unlock()

        clearStreamedTrack()
        setPlayerList(nil)

        outputPipe?.fileHandleForReading.readabilityHandler = nil
        errorPipe?.fileHandleForReading.readabilityHandler = nil
        if let process, process.isRunning {
            process.terminate()
        }
    }

    private func clearStreamProcess(_ process: Process) {
        streamLock.lock()
        guard streamProcess === process else {
            streamLock.unlock()
            return
        }
        let outputPipe = streamOutputPipe
        let errorPipe = streamErrorPipe
        streamProcess = nil
        streamOutputPipe = nil
        streamErrorPipe = nil
        streamBuffer = ""
        streamLock.unlock()

        clearStreamedTrack()
        setPlayerList(nil)

        outputPipe?.fileHandleForReading.readabilityHandler = nil
        errorPipe?.fileHandleForReading.readabilityHandler = nil
    }

    private func handleStreamData(_ data: Data) {
        guard !data.isEmpty, let chunk = String(data: data, encoding: .utf8) else { return }

        var lines: [String] = []
        streamLock.lock()
        streamBuffer += chunk
        while let range = streamBuffer.range(of: "\n") {
            lines.append(String(streamBuffer[..<range.lowerBound]))
            streamBuffer.removeSubrange(...range.lowerBound)
        }
        let callback = streamOnChange
        streamLock.unlock()

        var didReceivePayload = false
        for line in lines where processStreamLine(line) {
            didReceivePayload = true
        }
        if didReceivePayload {
            callback?()
        }
    }

    private func processStreamLine(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let data = trimmed.data(using: .utf8) else { return false }
        if let list = MediaRemotePlayerList(line: trimmed, receivedAt: Date()) {
            setPlayerList(list)
            return true
        }
        guard let payload = try? JSONDecoder().decode(NowPlayingPayload.self, from: data) else { return false }
        let track = track(from: payload) ?? .unavailable
        updateStreamedTrack(track)
        updateCachedTrack(track == .unavailable ? nil : track)
        return true
    }

    private func updateStreamedTrack(_ track: MediaTrack) {
        trackCacheLock.lock()
        streamedTrack = track
        streamedTrackDate = Date()
        trackCacheLock.unlock()
    }

    private func clearStreamedTrack() {
        trackCacheLock.lock()
        streamedTrack = nil
        streamedTrackDate = .distantPast
        trackCacheLock.unlock()
    }

    // macOS 15.4+ only answers MediaRemote requests from Apple platform
    // binaries, so the adapter dylib runs inside /usr/bin/perl. The python3
    // path is a legacy fallback: /usr/bin/python3 is a Command Line Tools
    // stub on machines without developer tools installed.
    private static let perlPath = "/usr/bin/perl"
    private static let perlLoader = "use DynaLoader; my $handle = DynaLoader::dl_load_file($ARGV[0], 0); exit 3 unless $handle; my $symbol = DynaLoader::dl_find_symbol($handle, 'notch_media_remote_perl_command'); exit 3 unless $symbol; DynaLoader::dl_install_xsub('main::notch_media_remote_perl_command', $symbol); main::notch_media_remote_perl_command();"

    private func run<T: Decodable>(command: String, decode type: T.Type) -> T? {
        guard let adapterURL else { return nil }

        let process = Process()
        if FileManager.default.isExecutableFile(atPath: Self.perlPath) {
            process.executableURL = URL(fileURLWithPath: Self.perlPath)
            process.arguments = ["-e", Self.perlLoader, adapterURL.path]
            var environment = ProcessInfo.processInfo.environment
            environment["NOTCH_MEDIA_REMOTE_COMMAND"] = command
            process.environment = environment
        } else {
            process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            process.arguments = ["-c", Self.pythonScript, adapterURL.path] + command.split(separator: ":").map(String.init)
        }

        let output = Pipe()
        let errorOutput = Pipe()
        process.standardOutput = output
        process.standardError = errorOutput

        do {
            try process.run()
        } catch {
            return nil
        }

        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            return nil
        }

        return try? JSONDecoder().decode(T.self, from: data)
    }

    private static func findAdapter() -> URL? {
        let bundleURL = Bundle.main.bundleURL
        let adapterName = "libNotchMediaRemoteAdapter.dylib"
        let candidates = [
            bundleURL.appendingPathComponent("Contents/Helpers/\(adapterName)"),
            bundleURL.deletingLastPathComponent().appendingPathComponent(adapterName)
        ]

        return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
    }
}

private final class NeteaseMusicMediaProvider: MediaProvider, @unchecked Sendable {
    private struct HistoryTrackPayload: Decodable {
        struct Artist: Decodable {
            var name: String?
        }

        struct Album: Decodable {
            var name: String?
        }

        var name: String?
        var duration: Double?
        var artists: [Artist]?
        var album: Album?
    }

    static let bundleIdentifier = "com.netease.163music"
    private static let sourceName = "网易云音乐"
    private static let cacheInterval: TimeInterval = 1
    private static let staleGrace: TimeInterval = 180
    private static let minimumStaleInterval: TimeInterval = 600

    private let cacheLock = NSLock()
    private var cachedTrack: MediaTrack?
    private var cachedDate = Date.distantPast
    private static let lastPlayedCacheInterval: TimeInterval = 5
    private var lastPlayed: MediaTrack?
    private var lastPlayedDate = Date.distantPast

    func currentTrack() -> MediaTrack {
        guard isRunning else { return .unavailable }

        let now = Date()
        cacheLock.lock()
        if let cachedTrack, now.timeIntervalSince(cachedDate) < Self.cacheInterval {
            cacheLock.unlock()
            return cachedTrack
        }
        cacheLock.unlock()

        let track = readLatestHistoryTrack(now: now) ?? .unavailable
        cacheLock.lock()
        cachedTrack = track
        cachedDate = now
        cacheLock.unlock()
        return track
    }

    func perform(_ action: MediaAction) {
        switch action {
        case .playPause, .previous, .next, .seek:
            break
        }
    }

    var isRunning: Bool {
        NSWorkspace.shared.runningApplications.contains { application in
            application.bundleIdentifier == Self.bundleIdentifier
        }
    }

    private var databaseURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Containers/com.netease.163music/Data/Documents/storage/sqlite_storage.sqlite3")
    }

    /// The most recent song in NetEase's history, without the staleness
    /// check: used only to recognise a song, not to claim it is playing.
    /// Cached briefly, since it runs sqlite.
    func lastPlayedTrack() -> MediaTrack? {
        let now = Date()
        cacheLock.lock()
        if now.timeIntervalSince(lastPlayedDate) < Self.lastPlayedCacheInterval {
            let cached = lastPlayed
            cacheLock.unlock()
            return cached
        }
        cacheLock.unlock()
        let track = readLatestHistoryTrack(now: now, ignoringStaleness: true)
        cacheLock.lock()
        lastPlayed = track
        lastPlayedDate = now
        cacheLock.unlock()
        return track
    }

    private func readLatestHistoryTrack(now: Date, ignoringStaleness: Bool = false) -> MediaTrack? {
        let databaseURL = databaseURL
        guard FileManager.default.fileExists(atPath: databaseURL.path) else { return nil }
        guard let output = runSQLite(
            databasePath: databaseURL.path,
            query: "select playtime, jsonStr from historyTracks order by playtime desc limit 1;"
        ) else {
            return nil
        }

        let row = output.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = row.split(separator: "\u{1F}", maxSplits: 1, omittingEmptySubsequences: false)
        guard
            parts.count == 2,
            let playtimeMilliseconds = TimeInterval(String(parts[0])),
            let data = String(parts[1]).data(using: .utf8),
            let payload = try? JSONDecoder().decode(HistoryTrackPayload.self, from: data)
        else {
            return nil
        }

        let title = payload.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !title.isEmpty else { return nil }

        let duration = normalizedDuration(payload.duration ?? 0)
        let startedAt = Date(timeIntervalSince1970: playtimeMilliseconds / 1000)
        let age = max(0, now.timeIntervalSince(startedAt))
        let staleInterval = max(duration + Self.staleGrace, Self.minimumStaleInterval)
        guard ignoringStaleness || age <= staleInterval else { return nil }

        let artist = payload.artists?
            .compactMap { $0.name?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: ", ") ?? ""
        let album = payload.album?.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        return MediaTrack(
            title: title,
            artist: artist,
            album: album,
            duration: duration,
            position: duration > 0 ? min(age, duration) : 0,
            playbackState: .playing,
            sourceName: Self.sourceName,
            sourceBundleIdentifier: Self.bundleIdentifier
        )
    }

    private func normalizedDuration(_ rawValue: Double) -> TimeInterval {
        let value = rawValue.isFinite ? max(0, rawValue) : 0
        return value > 1000 ? value / 1000 : value
    }

    private func runSQLite(databasePath: String, query: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        process.arguments = [
            "-readonly",
            "-separator",
            "\u{1F}",
            databasePath,
            query
        ]

        let output = Pipe()
        process.standardOutput = output
        process.standardError = Pipe()

        do {
            try process.run()
        } catch {
            return nil
        }

        let deadline = Date().addingTimeInterval(0.5)
        while process.isRunning, Date() < deadline {
            Thread.sleep(forTimeInterval: 0.02)
        }

        if process.isRunning {
            process.terminate()
            process.waitUntilExit()
            return nil
        }

        guard process.terminationStatus == 0 else { return nil }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8)
    }
}

private final class ScriptedMediaProvider: MediaProvider, @unchecked Sendable {
    private let appName: String
    let bundleIdentifier: String
    private let runner = AppleScriptRunner()

    init(appName: String, bundleIdentifier: String) {
        self.appName = appName
        self.bundleIdentifier = bundleIdentifier
    }

    func currentTrack() -> MediaTrack {
        guard isRunning else { return .unavailable }

        let script = """
        tell application "\(appName)"
          if player state is stopped then
            return "stopped\t\t\t0\t0"
          end if
          set trackName to name of current track
          set artistName to artist of current track
          set albumName to album of current track
          set trackDuration to duration of current track
          set trackPosition to player position
          return (player state as string) & "\t" & trackName & "\t" & artistName & "\t" & albumName & "\t" & trackDuration & "\t" & trackPosition
        end tell
        """

        guard let raw = runner.run(script) else { return .unavailable }
        let parts = raw.components(separatedBy: "\t")
        guard parts.count >= 6 else { return .unavailable }

        return MediaTrack(
            title: parts[1].isEmpty ? "No Track" : parts[1],
            artist: parts[2],
            album: parts[3],
            duration: TimeInterval(parts[4]) ?? 0,
            position: TimeInterval(parts[5]) ?? 0,
            playbackState: playbackState(from: parts[0]),
            sourceName: appName,
            sourceBundleIdentifier: bundleIdentifier
        )
    }

    func perform(_ action: MediaAction) {
        guard isRunning else { return }

        let command: String
        switch action {
        case .playPause:
            command = "playpause"
        case .previous:
            command = "previous track"
        case .next:
            command = "next track"
        case .seek(let target):
            let seconds = max(0, target.isFinite ? target : 0)
            command = "set player position to \(String(format: "%.3f", seconds))"
        }

        _ = runner.run("tell application \"\(appName)\" to \(command)")
    }

    var isRunning: Bool {
        NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == bundleIdentifier }
    }

    private func playbackState(from rawValue: String) -> PlaybackState {
        switch rawValue.lowercased() {
        case "playing":
            return .playing
        case "paused":
            return .paused
        case "stopped":
            return .stopped
        default:
            return .unavailable
        }
    }
}
