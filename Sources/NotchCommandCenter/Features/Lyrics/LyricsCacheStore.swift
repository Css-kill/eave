import CryptoKit
import Foundation
import NotchCommandCenterCore

/// One lookup's outcome; `lyrics == nil` records that no source had any.
struct LyricsCacheEntry: Codable, Equatable {
    var lyrics: Lyrics?
    var storedAt: Date
}

/// Lyrics already found, so a song is looked up once: the most recent ones
/// in memory, all of them on disk. "No lyrics" is trusted for a day only,
/// since services add lyrics over time.
final class LyricsCacheStore: @unchecked Sendable {
    static let missLifetime: TimeInterval = 24 * 3600

    private let directory: URL?
    private let memoryLimit: Int
    private let lock = NSLock()
    private var memory: [String: LyricsCacheEntry] = [:]
    private var recency: [String] = []

    init(directory: URL?, memoryLimit: Int = 50) {
        self.directory = directory
        self.memoryLimit = memoryLimit
        if let directory {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
    }

    static var defaultDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return base
            .appendingPathComponent("NotchCommandCenter", isDirectory: true)
            .appendingPathComponent("lyrics", isDirectory: true)
    }

    func entry(for key: String, now: Date) -> LyricsCacheEntry? {
        lock.lock()
        defer { lock.unlock() }

        let found = memory[key] ?? loadFromDisk(key)
        guard let found else { return nil }
        if found.lyrics == nil, now.timeIntervalSince(found.storedAt) > Self.missLifetime {
            return nil
        }
        remember(found, for: key)
        return found
    }

    func store(_ entry: LyricsCacheEntry, for key: String) {
        lock.lock()
        defer { lock.unlock() }

        remember(entry, for: key)
        guard let url = fileURL(for: key), let data = try? JSONEncoder().encode(entry) else { return }
        try? data.write(to: url, options: [.atomic])
    }

    private func remember(_ entry: LyricsCacheEntry, for key: String) {
        memory[key] = entry
        recency.removeAll { $0 == key }
        recency.append(key)
        while recency.count > memoryLimit {
            memory[recency.removeFirst()] = nil
        }
    }

    private func loadFromDisk(_ key: String) -> LyricsCacheEntry? {
        guard let url = fileURL(for: key), let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(LyricsCacheEntry.self, from: data)
    }

    /// Hashed, so song names never appear as file names.
    private func fileURL(for key: String) -> URL? {
        guard let directory else { return nil }
        let digest = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return directory.appendingPathComponent("\(digest).json")
    }
}
