import Foundation
import Testing
@testable import NotchCommandCenter
import NotchCommandCenterCore

@Suite("Lyrics sources")
struct LyricsSourcesTests {
    @Test("NetEase search results are decoded, length in milliseconds")
    func netEaseSearchIsDecoded() throws {
        let json = #"{"result":{"songs":[{"id":185811,"name":"晴天","artists":[{"name":"周杰伦"}],"duration":269000}]}}"#
        #expect(try NetEaseLyricsSource.candidates(from: Data(json.utf8)) == [
            LyricsCandidate(id: "185811", title: "晴天", artists: ["周杰伦"], duration: 269),
        ])
    }

    @Test("a NetEase search with no songs is an empty list")
    func netEaseEmptySearchIsEmpty() throws {
        #expect(try NetEaseLyricsSource.candidates(from: Data(#"{"result":{"songCount":0}}"#.utf8)).isEmpty)
    }

    @Test("NetEase lyric text is extracted")
    func netEaseLyricIsExtracted() throws {
        #expect(try NetEaseLyricsSource.lyricText(from: Data(#"{"lrc":{"lyric":"[00:01.00]a"},"code":200}"#.utf8)) == "[00:01.00]a")
    }

    @Test("QQ Music search results are decoded")
    func qqSearchIsDecoded() throws {
        let json = #"{"req":{"data":{"body":{"song":{"list":[{"mid":"0039MnYb0qxYhV","name":"晴天","singer":[{"name":"周杰伦"}],"interval":269}]}}}}}"#
        let candidates = try QQMusicLyricsSource.candidates(from: Data(json.utf8))
        #expect(candidates == [LyricsCandidate(id: "0039MnYb0qxYhV", title: "晴天", artists: ["周杰伦"], duration: 269)])
    }

    @Test("QQ Music lyric entities are decoded")
    func qqLyricEntitiesAreDecoded() throws {
        #expect(try QQMusicLyricsSource.lyricText(from: Data(#"{"lyric":"[00:01.00]I&apos;m here &amp; now &#65;"}"#.utf8)) == "[00:01.00]I'm here & now A")
    }

    @Test("LRCLIB synced lyrics are used")
    func lrclibSyncedLyricsAreUsed() throws {
        #expect(try LRCLIBLyricsSource.lyricText(from: Data(#"{"instrumental":false,"syncedLyrics":"[00:09.65] The club"}"#.utf8)) == "[00:09.65] The club")
    }

    @Test("an LRCLIB instrumental is no lyrics")
    func lrclibInstrumentalIsNoLyrics() throws {
        #expect(try LRCLIBLyricsSource.lyricText(from: Data(#"{"instrumental":true,"syncedLyrics":null}"#.utf8)) == nil)
    }

    @Test("a page that is not JSON is an error, not an empty result")
    func malformedSearchThrows() {
        #expect(throws: (any Error).self) {
            try NetEaseLyricsSource.candidates(from: Data("<html>".utf8))
        }
    }

    @Test("a NetEase refusal is an error, not an empty search")
    func netEaseRefusalThrows() {
        #expect(throws: (any Error).self) {
            try NetEaseLyricsSource.candidates(from: Data(#"{"code":-460,"message":"Cheating"}"#.utf8))
        }
    }

    @Test("a QQ Music error reply is an error, not an empty search")
    func qqErrorThrows() {
        #expect(throws: (any Error).self) {
            try QQMusicLyricsSource.candidates(from: Data(#"{"code":0,"req":{"code":2001}}"#.utf8))
        }
    }

    @Test("a lyric reply that is not JSON is an error")
    func malformedLyricThrows() {
        #expect(throws: (any Error).self) {
            try NetEaseLyricsSource.lyricText(from: Data("<html>".utf8))
        }
    }

    @Test("NetEase saying a song has no lyrics is no lyrics")
    func netEaseNoLyricIsNil() throws {
        #expect(try NetEaseLyricsSource.lyricText(from: Data(#"{"nolyric":true,"code":200}"#.utf8)) == nil)
    }
}
