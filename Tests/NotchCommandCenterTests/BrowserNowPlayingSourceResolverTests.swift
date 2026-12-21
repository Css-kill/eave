import Testing
@testable import NotchCommandCenter

@Suite("Browser now playing source resolver")
struct BrowserNowPlayingSourceResolverTests {
    @Test("matches Chrome tab title with site suffix")
    func matchesChromeTabTitleWithSiteSuffix() {
        #expect(
            BrowserNowPlayingSourceResolver.titleMatches(
                mediaTitle: "老实人sask英雄联盟直播_老实人sask视频直播",
                tabTitle: "老实人sask英雄联盟直播_老实人sask视频直播 - 虎牙直播"
            )
        )
    }

    @Test("matches titles across whitespace and punctuation")
    func matchesTitlesAcrossWhitespaceAndPunctuation() {
        #expect(
            BrowserNowPlayingSourceResolver.titleMatches(
                mediaTitle: "老实人 sask 英雄联盟直播",
                tabTitle: "老实人sask英雄联盟直播_老实人sask视频直播 - 虎牙直播"
            )
        )
    }

    @Test("does not match unrelated tab titles")
    func doesNotMatchUnrelatedTabTitles() {
        #expect(
            !BrowserNowPlayingSourceResolver.titleMatches(
                mediaTitle: "老实人sask英雄联盟直播_老实人sask视频直播",
                tabTitle: "Report a Problem"
            )
        )
    }

    @Test("does not match short generic titles")
    func doesNotMatchShortGenericTitles() {
        #expect(
            !BrowserNowPlayingSourceResolver.titleMatches(
                mediaTitle: "抖音",
                tabTitle: "抖音"
            )
        )
    }
}
