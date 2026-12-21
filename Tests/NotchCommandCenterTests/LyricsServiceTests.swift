import Foundation
import Testing
@testable import NotchCommandCenter
import NotchCommandCenterCore

/// A lyrics source that answers from a script and records what it was asked.
final class ScriptedLyricsSource: LyricsSource, @unchecked Sendable {
    enum Answer {
        case lyrics(String)
        case none
        case failure
    }

    let id: LyricsSourceID
    private let answer: Answer
    private let lock = NSLock()
    private var asked: [LyricsQuery] = []

    init(_ id: LyricsSourceID, _ answer: Answer) {
        self.id = id
        self.answer = answer
    }

    var queries: [LyricsQuery] {
        lock.withLock { asked }
    }

    func lyrics(for query: LyricsQuery) async throws -> String? {
        lock.withLock { asked.append(query) }
        switch answer {
        case .lyrics(let text): return text
        case .none: return nil
        case .failure: throw URLError(.notConnectedToInternet)
        }
    }
}

final class TestClock: @unchecked Sendable {
    var now = Date(timeIntervalSince1970: 1_000_000)
}

@MainActor
@Suite("Lyrics service")
struct LyricsServiceTests {
    private static let lrc = "[00:01.00]one\n[00:02.00]two\n[00:03.00]three"
    private let song = LyricsQuery(title: "Song", artist: "Artist", duration: 200)

    private func fetch(_ service: LyricsService, _ query: LyricsQuery, bundle: String? = nil) async -> Lyrics? {
        await withCheckedContinuation { continuation in
            service.request(query, bundleIdentifier: bundle) { _, lyrics in
                continuation.resume(returning: lyrics)
            }
        }
    }

    @Test("lyrics already in the cache need no network")
    func cachedLyricsSkipTheNetwork() async {
        let source = ScriptedLyricsSource(.netease, .lyrics(Self.lrc))
        let cache = LyricsCacheStore(directory: nil)
        let stored = LyricsParser.parse(Self.lrc)
        cache.store(LyricsCacheEntry(lyrics: stored, storedAt: Date()), for: song.cacheKey)
        let service = LyricsService(sources: [source], cache: cache, debounce: .zero)

        #expect(await fetch(service, song) == stored)
        #expect(source.queries.isEmpty)
    }

    @Test("skipping through songs looks up only the one that stays")
    func onlyTheLastQueryInABurstIsFetched() async {
        let source = ScriptedLyricsSource(.netease, .lyrics(Self.lrc))
        let service = LyricsService(sources: [source], cache: LyricsCacheStore(directory: nil), debounce: .milliseconds(50))
        let first = LyricsQuery(title: "First", artist: "A", duration: 100)
        let second = LyricsQuery(title: "Second", artist: "A", duration: 100)

        service.request(first, bundleIdentifier: nil) { _, _ in }
        service.request(second, bundleIdentifier: nil) { _, _ in }
        _ = await fetch(service, song)

        #expect(source.queries == [song])
    }

    @Test("sources are asked in order until one has lyrics")
    func sourcesAreTriedInOrderUntilOneHasLyrics() async {
        let netease = ScriptedLyricsSource(.netease, .none)
        let qq = ScriptedLyricsSource(.qqMusic, .lyrics(Self.lrc))
        let lrclib = ScriptedLyricsSource(.lrclib, .lyrics(Self.lrc))
        let service = LyricsService(sources: [lrclib, qq, netease], cache: LyricsCacheStore(directory: nil), debounce: .zero)

        let lyrics = await fetch(service, song, bundle: "com.spotify.client")

        #expect(lyrics == LyricsParser.parse(Self.lrc))
        #expect(netease.queries.count == 1)
        #expect(qq.queries.count == 1)
        #expect(lrclib.queries.isEmpty)
    }

    @Test("a song with no lyrics anywhere is not asked again for a day")
    func missIsRememberedForADay() async {
        let source = ScriptedLyricsSource(.netease, .none)
        let clock = TestClock()
        let service = LyricsService(
            sources: [source],
            cache: LyricsCacheStore(directory: nil),
            debounce: .zero,
            now: { clock.now }
        )

        #expect(await fetch(service, song) == nil)
        clock.now += 23 * 3600
        #expect(await fetch(service, song) == nil)
        #expect(source.queries.count == 1)
        clock.now += 2 * 3600
        _ = await fetch(service, song)
        #expect(source.queries.count == 2)
    }

    @Test("a lookup that failed is not remembered as no lyrics")
    func networkFailureIsNotCachedAsMiss() async {
        let failing = ScriptedLyricsSource(.netease, .failure)
        let empty = ScriptedLyricsSource(.qqMusic, .none)
        let cache = LyricsCacheStore(directory: nil)
        let service = LyricsService(sources: [failing, empty], cache: cache, debounce: .zero)

        #expect(await fetch(service, song) == nil)
        #expect(cache.entry(for: song.cacheKey, now: Date()) == nil)
    }

    @Test("lyrics saved to disk are found by a new store")
    func diskCacheSurvivesANewStore() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let entry = LyricsCacheEntry(lyrics: LyricsParser.parse(Self.lrc), storedAt: Date(timeIntervalSince1970: 5))

        LyricsCacheStore(directory: directory).store(entry, for: song.cacheKey)

        #expect(LyricsCacheStore(directory: directory).entry(for: song.cacheKey, now: Date(timeIntervalSince1970: 10)) == entry)
    }
}
