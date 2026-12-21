import Foundation
import NotchCommandCenterCore

protocol ClipboardStoring {
    func load(limit: Int) -> ClipboardHistory
    func save(_ history: ClipboardHistory)
}

final class JSONClipboardStore: ClipboardStoring {
    private let fileURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(fileManager: FileManager = .default) {
        let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let directory = baseURL.appendingPathComponent("NotchCommandCenter", isDirectory: true)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        self.fileURL = directory.appendingPathComponent("clipboard-history.json")
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    }

    func load(limit: Int) -> ClipboardHistory {
        guard
            let data = try? Data(contentsOf: fileURL),
            var history = try? decoder.decode(ClipboardHistory.self, from: data)
        else {
            return ClipboardHistory(limit: limit)
        }
        history.limit = limit
        return history
    }

    func save(_ history: ClipboardHistory) {
        guard let data = try? encoder.encode(history) else { return }
        try? data.write(to: fileURL, options: [.atomic])
    }
}

protocol FileShelfStoring {
    func load(limit: Int) -> FileShelf
    func save(_ shelf: FileShelf)
}

final class JSONFileShelfStore: FileShelfStoring {
    private let fileURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(fileManager: FileManager = .default) {
        let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let directory = baseURL.appendingPathComponent("NotchCommandCenter", isDirectory: true)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        self.fileURL = directory.appendingPathComponent("file-shelf.json")
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    }

    func load(limit: Int) -> FileShelf {
        guard
            let data = try? Data(contentsOf: fileURL),
            var shelf = try? decoder.decode(FileShelf.self, from: data)
        else {
            return FileShelf(limit: limit)
        }
        shelf.limit = limit
        return shelf
    }

    func save(_ shelf: FileShelf) {
        guard let data = try? encoder.encode(shelf) else { return }
        try? data.write(to: fileURL, options: [.atomic])
    }
}
