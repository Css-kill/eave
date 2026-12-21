import AppKit
import CoreAudio
import Darwin
import NotchCommandCenterCore

/// Finds apps that are playing sound right now, using Core Audio's process
/// objects (macOS 14.2+). Used when an app plays audio without publishing
/// Now Playing information, which is common for Electron and video apps.
final class AudioOutputProcessDetector: @unchecked Sendable {
    struct Source: Equatable {
        var bundleIdentifier: String
        var name: String
    }

    private let lock = NSLock()
    private var lastSource: Source?

    func currentTrack() -> MediaTrack? {
        snapshot().preferred
    }

    /// Every app making sound, plus the one to show when only one is wanted.
    func snapshot() -> (preferred: MediaTrack?, all: [MediaTrack]) {
        guard #available(macOS 14.2, *) else { return (nil, []) }
        let sources = Self.playingSources()
        let all = sources.map { MediaTrack.audioOutput(appName: $0.name, bundleIdentifier: $0.bundleIdentifier) }

        lock.lock()
        let source = AudioOutputSourcePolicy.preferredSource(among: sources, current: lastSource)
        lastSource = source
        lock.unlock()

        guard let source else { return (nil, all) }
        return (.audioOutput(appName: source.name, bundleIdentifier: source.bundleIdentifier), all)
    }

    @available(macOS 14.2, *)
    private static func playingSources() -> [Source] {
        let ownBundleIdentifier = Bundle.main.bundleIdentifier
        var seen = Set<String>()
        var result: [Source] = []

        for object in processObjects() where isRunningOutput(object) {
            guard
                let pid = processID(of: object),
                let appPath = appBundlePath(for: pid),
                let bundle = Bundle(path: appPath),
                AudioOutputSourcePolicy.isEligible(
                    bundleIdentifier: bundle.bundleIdentifier,
                    ownBundleIdentifier: ownBundleIdentifier
                ),
                let bundleIdentifier = bundle.bundleIdentifier,
                seen.insert(bundleIdentifier).inserted
            else { continue }

            result.append(Source(bundleIdentifier: bundleIdentifier, name: displayName(of: bundle, path: appPath)))
        }
        return result
    }

    @available(macOS 14.2, *)
    private static func processObjects() -> [AudioObjectID] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyProcessObjectList,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size) == noErr,
              size > 0
        else { return [] }

        var objects = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &objects) == noErr else {
            return []
        }
        return objects
    }

    @available(macOS 14.2, *)
    private static func isRunningOutput(_ object: AudioObjectID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioProcessPropertyIsRunningOutput,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr && value != 0
    }

    @available(macOS 14.2, *)
    private static func processID(of object: AudioObjectID) -> pid_t? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioProcessPropertyPID,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var pid: pid_t = 0
        var size = UInt32(MemoryLayout<pid_t>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &pid) == noErr, pid > 0 else { return nil }
        return pid
    }

    private static func appBundlePath(for pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return nil }
        return AudioOutputSourcePolicy.outermostAppBundlePath(executablePath: String(cString: buffer))
    }

    private static func displayName(of bundle: Bundle, path: String) -> String {
        if let name = FileManager.default.displayName(atPath: path) as String?, !name.isEmpty {
            return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
        }
        return (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? bundle.bundleIdentifier
            ?? path
    }
}
