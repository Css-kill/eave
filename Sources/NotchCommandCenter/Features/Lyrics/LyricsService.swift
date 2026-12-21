import Foundation
import NotchCommandCenterCore

/// Finds lyrics for the song that is playing. Waits a moment after each
/// change so skipping through songs looks up only the one that stays, then
/// asks the cache and the sources in turn, off the main thread.
@MainActor
final class LyricsService {
    private enum Outcome: Sendable {
        case found(Lyrics)
        case none
        case failed
    }

    private let sources: [LyricsSourceID: any LyricsSource]
    private let cache: LyricsCacheStore
    private let debounce: Duration
    private let now: @Sendable () -> Date
    private var task: Task<Void, Never>?

    init(
        sources: [any LyricsSource],
        cache: LyricsCacheStore,
        debounce: Duration = .seconds(1),
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.sources = Dictionary(sources.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.cache = cache
        self.debounce = debounce
        self.now = now
    }

    /// Replaces any lookup still waiting or running; only the latest one
    /// calls back.
    func request(
        _ query: LyricsQuery,
        bundleIdentifier: String?,
        completion: @escaping @MainActor (LyricsQuery, Lyrics?) -> Void
    ) {
        task?.cancel()
        let ordered = LyricsSourceOrder.order(forBundleIdentifier: bundleIdentifier).compactMap { sources[$0] }
        let cache = cache
        let debounce = debounce
        let now = now

        task = Task {
            if debounce > .zero {
                try? await Task.sleep(for: debounce)
            }
            guard !Task.isCancelled else { return }

            let key = query.cacheKey
            if let entry = cache.entry(for: key, now: now()) {
                completion(query, entry.lyrics)
                return
            }

            let outcome = await Self.lookUp(query, in: ordered)
            guard !Task.isCancelled else { return }

            switch outcome {
            case .found(let lyrics):
                cache.store(LyricsCacheEntry(lyrics: lyrics, storedAt: now()), for: key)
                completion(query, lyrics)
            case .none:
                cache.store(LyricsCacheEntry(lyrics: nil, storedAt: now()), for: key)
                completion(query, nil)
            case .failed:
                completion(query, nil)
            }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
    }

    /// "None" only when every source answered and none had lyrics; one
    /// source that could not be reached makes it a failure, not a miss.
    nonisolated private static func lookUp(_ query: LyricsQuery, in sources: [any LyricsSource]) async -> Outcome {
        var anyFailed = false
        for source in sources {
            if Task.isCancelled { return .failed }
            do {
                if let text = try await source.lyrics(for: query), let lyrics = LyricsParser.parse(text) {
                    return .found(lyrics)
                }
            } catch {
                anyFailed = true
            }
        }
        return anyFailed ? .failed : .none
    }
}
