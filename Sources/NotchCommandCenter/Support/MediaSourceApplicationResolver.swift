import AppKit
import NotchCommandCenterCore

enum MediaSourceApplicationResolver {
    static func displayName(bundleIdentifier: String) -> String? {
        guard
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier),
            let bundle = Bundle(url: url)
        else {
            return nil
        }

        if let displayName = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String, !displayName.isEmpty {
            return displayName
        }
        if let name = bundle.object(forInfoDictionaryKey: "CFBundleName") as? String, !name.isEmpty {
            return name
        }
        return url.deletingPathExtension().lastPathComponent
    }

    /// Views ask for the icon and openability on every render, so resolved
    /// applications are cached per source. Misses are not cached: the source
    /// app may simply not be running or installed yet.
    @MainActor private static var resolvedApplications: [String: (url: URL, icon: NSImage)] = [:]

    @MainActor
    static func icon(for track: MediaTrack) -> NSImage? {
        resolvedApplication(for: track)?.icon
    }

    @MainActor
    static func canOpen(track: MediaTrack) -> Bool {
        resolvedApplication(for: track) != nil || runningApplication(for: track) != nil
    }

    @MainActor
    private static func resolvedApplication(for track: MediaTrack) -> (url: URL, icon: NSImage)? {
        let key = cacheKey(for: track)
        if let key, let cached = resolvedApplications[key] {
            return cached
        }

        guard let url = applicationURL(for: track) else { return nil }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icon.size = NSSize(width: 64, height: 64)
        let resolved = (url: url, icon: icon)
        if let key {
            resolvedApplications[key] = resolved
        }
        return resolved
    }

    private static func cacheKey(for track: MediaTrack) -> String? {
        if let bundleIdentifier = track.sourceBundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines), !bundleIdentifier.isEmpty {
            return "bundle:\(bundleIdentifier)"
        }

        let sourceName = normalized(track.sourceName)
        guard !sourceName.isEmpty, sourceName != "system" else { return nil }
        return "name:\(sourceName)"
    }

    @MainActor
    @discardableResult
    static func open(track: MediaTrack) -> Bool {
        if BrowserNowPlayingSourceResolver.openMatchingChromeTab(for: track) {
            return true
        }

        if let url = applicationURL(for: track) {
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = true
            NSWorkspace.shared.openApplication(at: url, configuration: configuration) { application, _ in
                application?.activate(options: [.activateAllWindows])
            }
            return true
        }

        guard let application = runningApplication(for: track) else { return false }
        return application.activate(options: [.activateAllWindows])
    }

    private static func applicationURL(for track: MediaTrack) -> URL? {
        if
            let bundleIdentifier = track.sourceBundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines),
            !bundleIdentifier.isEmpty,
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier)
        {
            return url
        }

        return runningApplication(for: track)?.bundleURL
    }

    private static func runningApplication(for track: MediaTrack) -> NSRunningApplication? {
        if let bundleIdentifier = track.sourceBundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines), !bundleIdentifier.isEmpty {
            return NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == bundleIdentifier }
        }

        let sourceName = normalized(track.sourceName)
        guard !sourceName.isEmpty, sourceName != "system" else { return nil }

        return NSWorkspace.shared.runningApplications.first { application in
            normalized(application.localizedName ?? "") == sourceName
        }
    }

    private static func normalized(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .lowercased()
    }
}
