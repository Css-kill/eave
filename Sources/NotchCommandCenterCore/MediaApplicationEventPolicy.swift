import Foundation

public enum MediaApplicationEventPolicy {
    private static let mediaBundleIdentifiers: Set<String> = [
        "com.apple.Music",
        "com.spotify.client",
        "com.netease.163music",
        "com.google.Chrome",
        "com.apple.Safari",
        "com.microsoft.edgemac",
        "org.mozilla.firefox",
        "com.amazon.music",
        "com.tidal.desktop",
        "tv.plex.plexamp",
        "com.roon.Roon",
        "com.audirvana.Audirvana-Studio",
        "com.vox.vox",
        "com.coppertino.Vox"
    ]

    public static func shouldRefreshMedia(for bundleIdentifier: String?) -> Bool {
        guard let bundleIdentifier else { return false }
        let normalized = bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return false }
        return mediaBundleIdentifiers.contains(normalized)
    }
}
