import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("Lyrics parser")
struct LyricsParserTests {
    @Test("timed lines are read and put in time order")
    func parsesTimedLines() throws {
        let lyrics = try #require(LyricsParser.parse("[00:12.50]第一句\n[01:02.3]第二句\n[00:20.000]中间"))
        #expect(lyrics.lines.map(\.text) == ["第一句", "中间", "第二句"])
        #expect(lyrics.lines.map(\.time) == [12.5, 20, 62.3])
    }

    @Test("a line with several time tags appears at each of them")
    func expandsMultipleTagsOnOneLine() throws {
        let lyrics = try #require(LyricsParser.parse("[00:10.00][00:30.00]副歌\n[00:20.00]主歌\n[00:40.00]结尾"))
        #expect(lyrics.lines.map(\.text) == ["副歌", "主歌", "副歌", "结尾"])
    }

    @Test("a positive offset moves every line earlier")
    func appliesOffsetInMilliseconds() throws {
        let lyrics = try #require(LyricsParser.parse("[offset:+500]\n[00:10.00]a\n[00:11.00]b\n[00:12.00]c"))
        #expect(lyrics.lines.first?.time == 9.5)
    }

    @Test("metadata, empty lines and credit lines are left out")
    func dropsMetadataEmptyAndCreditLines() throws {
        let lrc = "[ti:晴天]\n[ar:周杰伦]\n[00:00.00] 作词 : 周杰伦\n[00:02.25]词：周杰伦\n[00:06.75]编曲：周杰伦\n[00:08.00]\n[00:29.00]故事的小黄花\n[00:32.00]从出生那年就飘着\n[00:36.00]童年的荡秋千"
        let lyrics = try #require(LyricsParser.parse(lrc))
        #expect(lyrics.lines.map(\.text) == ["故事的小黄花", "从出生那年就飘着", "童年的荡秋千"])
    }

    @Test("credits alone are no lyrics")
    func creditsOnlyIsNoLyrics() {
        #expect(LyricsParser.parse("[00:00.00]作词：A\n[00:01.00]作曲：B") == nil)
    }

    @Test("an instrumental placeholder is no lyrics")
    func instrumentalPlaceholderIsNoLyrics() {
        #expect(LyricsParser.parse("[00:00.000] 纯音乐，请欣赏\n") == nil)
    }

    @Test("text without times is no lyrics")
    func plainTextWithoutTimesIsNoLyrics() {
        #expect(LyricsParser.parse("第一句\n第二句\n第三句") == nil)
    }

    private let sample = Lyrics(lines: [
        LyricLine(time: 10, text: "a"),
        LyricLine(time: 20, text: "b"),
        LyricLine(time: 30, text: "c"),
    ])

    @Test("nothing shows before the first line")
    func nothingBeforeTheFirstLine() {
        #expect(LyricsTimeline.position(at: 5, in: sample) == .init(current: nil, next: nil))
    }

    @Test("the current line is the last one that has started")
    func picksTheLineThatHasStarted() {
        #expect(LyricsTimeline.position(at: 20, in: sample) == .init(current: 1, next: 2))
        #expect(LyricsTimeline.position(at: 99, in: sample) == .init(current: 2, next: nil))
    }

    @Test("seeking back picks an earlier line")
    func seekingBackwardPicksEarlierLine() {
        _ = LyricsTimeline.position(at: 29, in: sample)
        #expect(LyricsTimeline.position(at: 12, in: sample).current == 0)
    }

    @Test("an instrumental with a long credit block is no lyrics")
    func instrumentalWithCreditsIsNoLyrics() {
        let lrc = "[00:00.00]作曲 : A\n[00:00.50]编曲 : B\n[00:01.00]吉他 : C\n[00:01.50]贝斯 : D\n[00:02.00]混音师 : E\n[00:02.50]母带工程师 : F\n[00:03.00]纯音乐，请欣赏"
        #expect(LyricsParser.parse(lrc) == nil)
    }

    @Test("bilingual and English credit labels are credits")
    func bilingualCreditsAreNoLyrics() {
        let lrc = "[00:00.00]作词 Lyricist：A\n[00:01.00]作曲 Composer：B\n[00:02.00]Lyrics by: A\n[00:03.00]Written by: C"
        #expect(LyricsParser.parse(lrc) == nil)
    }

    @Test("the title line at the very start is left out")
    func leadingTitleLineIsDropped() throws {
        let lrc = "[00:00.00]晴天 - 周杰伦 (Jay Chou)\n[00:02.25]词：周杰伦\n[00:29.00]故事的小黄花\n[00:32.00]从出生那年就飘着\n[00:36.00]童年的荡秋千"
        #expect(try #require(LyricsParser.parse(lrc)).lines.first?.text == "故事的小黄花")
    }

    @Test("a colon inside the sung lyrics is kept")
    func colonAfterTheFirstLineIsKept() throws {
        let lrc = "[00:10.00]第一句\n[00:12.00]他说：我爱你\n[00:14.00]第三句"
        #expect(try #require(LyricsParser.parse(lrc)).lines.count == 3)
    }

    @Test("between position updates the lyric clock keeps running while playing")
    func clockRunsBetweenUpdates() {
        let anchor = Date(timeIntervalSince1970: 1000)
        let now = anchor.addingTimeInterval(0.6)
        #expect(abs(LyricsTimeline.clock(position: 10, at: anchor, now: now, isPlaying: true, offset: 0) - 10.6) < 0.000_001)
        #expect(abs(LyricsTimeline.clock(position: 10, at: anchor, now: now, isPlaying: false, offset: 0) - 10) < 0.000_001)
    }

    @Test("the lyric clock stops running when updates stop arriving")
    func clockIsCapped() {
        let anchor = Date(timeIntervalSince1970: 1000)
        #expect(abs(LyricsTimeline.clock(position: 10, at: anchor, now: anchor.addingTimeInterval(9), isPlaying: true, offset: 0) - 11.5) < 0.000_001)
    }

    @Test("a positive offset shows lines earlier")
    func offsetShiftsTheClock() {
        let anchor = Date(timeIntervalSince1970: 1000)
        #expect(abs(LyricsTimeline.clock(position: 10, at: anchor, now: anchor, isPlaying: false, offset: 0.5) - 10.5) < 0.000_001)
        #expect(abs(LyricsTimeline.clock(position: 10, at: anchor, now: anchor, isPlaying: false, offset: -1) - 9) < 0.000_001)
    }

    @Test("the menu bar shows a line only while playing and after the first line")
    func shownLineRules() {
        let lyrics = Lyrics(lines: [LyricLine(time: 5, text: "a"), LyricLine(time: 8, text: "b"), LyricLine(time: 9, text: "c")])
        #expect(LyricsTimeline.shownLine(at: 6, in: lyrics, isPlaying: true) == 0)
        #expect(LyricsTimeline.shownLine(at: 6, in: lyrics, isPlaying: false) == nil)
        #expect(LyricsTimeline.shownLine(at: 1, in: lyrics, isPlaying: true) == nil)
        #expect(LyricsTimeline.shownLine(at: 6, in: nil, isPlaying: true) == nil)
    }
}
