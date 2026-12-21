import Foundation

public enum MediaPlaybackNotificationPolicy {
    public static let distributedNotificationNames: [String] = [
        "com.apple.Music.playerInfo",
        "com.apple.iTunes.playerInfo",
        "com.spotify.client.PlaybackStateChanged"
    ]

    public static func shouldRefreshMedia(for notificationName: String?) -> Bool {
        guard let notificationName else { return false }
        let normalized = notificationName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return false }
        return distributedNotificationNames.contains(normalized)
    }
}
