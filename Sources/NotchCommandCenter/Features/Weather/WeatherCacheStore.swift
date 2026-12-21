import Foundation
import NotchCommandCenterCore

protocol WeatherCacheStoring {
    func load() -> WeatherSnapshot?
    func save(_ snapshot: WeatherSnapshot)
}

final class JSONWeatherCacheStore: WeatherCacheStoring {
    private let fileURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(fileManager: FileManager = .default) {
        let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let directory = baseURL.appendingPathComponent("NotchCommandCenter", isDirectory: true)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        self.fileURL = directory.appendingPathComponent("weather-cache.json")
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    }

    func load() -> WeatherSnapshot? {
        guard
            let data = try? Data(contentsOf: fileURL),
            let snapshot = try? decoder.decode(WeatherSnapshot.self, from: data)
        else {
            return nil
        }
        return snapshot
    }

    func save(_ snapshot: WeatherSnapshot) {
        guard let data = try? encoder.encode(snapshot) else { return }
        try? data.write(to: fileURL, options: [.atomic])
    }
}
