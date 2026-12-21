import Foundation
import NotchCommandCenterCore

protocol ColorHistoryStoring {
    func load(limit: Int) -> ColorHistory
    func save(_ history: ColorHistory)
}

final class JSONColorHistoryStore: ColorHistoryStoring {
    private let fileURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(fileManager: FileManager = .default) {
        let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let directory = baseURL.appendingPathComponent("NotchCommandCenter", isDirectory: true)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        self.fileURL = directory.appendingPathComponent("color-history.json")
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    }

    func load(limit: Int) -> ColorHistory {
        guard
            let data = try? Data(contentsOf: fileURL),
            var history = try? decoder.decode(ColorHistory.self, from: data)
        else {
            return ColorHistory(limit: limit)
        }
        history.limit = limit
        return history
    }

    func save(_ history: ColorHistory) {
        guard let data = try? encoder.encode(history) else { return }
        try? data.write(to: fileURL, options: [.atomic])
    }
}
