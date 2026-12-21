import Testing
import NotchCommandCenterCore

@Suite("Media playback notification policy")
struct MediaPlaybackNotificationPolicyTests {
    @Test("refreshes for Apple Music and Spotify playback notifications")
    func refreshesForKnownPlaybackNotifications() {
        #expect(MediaPlaybackNotificationPolicy.shouldRefreshMedia(for: "com.apple.Music.playerInfo"))
        #expect(MediaPlaybackNotificationPolicy.shouldRefreshMedia(for: "com.apple.iTunes.playerInfo"))
        #expect(MediaPlaybackNotificationPolicy.shouldRefreshMedia(for: "com.spotify.client.PlaybackStateChanged"))
    }

    @Test("ignores unrelated notification names")
    func ignoresUnrelatedNotificationNames() {
        #expect(!MediaPlaybackNotificationPolicy.shouldRefreshMedia(for: nil))
        #expect(!MediaPlaybackNotificationPolicy.shouldRefreshMedia(for: ""))
        #expect(!MediaPlaybackNotificationPolicy.shouldRefreshMedia(for: "com.apple.screenIsLocked"))
    }
}
