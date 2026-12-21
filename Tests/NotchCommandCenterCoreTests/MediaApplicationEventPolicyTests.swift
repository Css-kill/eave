import Testing
import NotchCommandCenterCore

@Suite("Media application event policy")
struct MediaApplicationEventPolicyTests {
    @Test("refreshes media when supported player or browser apps launch or terminate")
    func refreshesForSupportedMediaApplications() {
        #expect(MediaApplicationEventPolicy.shouldRefreshMedia(for: "com.apple.Music"))
        #expect(MediaApplicationEventPolicy.shouldRefreshMedia(for: "com.spotify.client"))
        #expect(MediaApplicationEventPolicy.shouldRefreshMedia(for: "com.netease.163music"))
        #expect(MediaApplicationEventPolicy.shouldRefreshMedia(for: "com.google.Chrome"))
        #expect(MediaApplicationEventPolicy.shouldRefreshMedia(for: " com.apple.Safari "))
    }

    @Test("ignores unrelated or missing bundle identifiers")
    func ignoresUnrelatedApplications() {
        #expect(!MediaApplicationEventPolicy.shouldRefreshMedia(for: nil))
        #expect(!MediaApplicationEventPolicy.shouldRefreshMedia(for: ""))
        #expect(!MediaApplicationEventPolicy.shouldRefreshMedia(for: "com.apple.finder"))
        #expect(!MediaApplicationEventPolicy.shouldRefreshMedia(for: "com.apple.Terminal"))
    }
}
