import Foundation

public struct FileShelfItem: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var url: URL
    public var addedAt: Date
    public var isPinned: Bool

    public init(id: UUID = UUID(), url: URL, addedAt: Date = Date(), isPinned: Bool = false) {
        self.id = id
        self.url = url
        self.addedAt = addedAt
        self.isPinned = isPinned
    }

    public var displayName: String {
        url.lastPathComponent.isEmpty ? url.path : url.lastPathComponent
    }
}

public struct FileShelf: Codable, Equatable, Sendable {
    public private(set) var items: [FileShelfItem]
    public var limit: Int

    public init(items: [FileShelfItem] = [], limit: Int = 12) {
        self.items = items
        self.limit = max(1, limit)
        capUnpinnedItems()
    }

    public mutating func add(_ url: URL, now: Date = Date()) {
        let existingPinned = items.first(where: { $0.url.standardizedFileURL == url.standardizedFileURL })?.isPinned ?? false
        items.removeAll { $0.url.standardizedFileURL == url.standardizedFileURL }
        items.insert(FileShelfItem(url: url.standardizedFileURL, addedAt: now, isPinned: existingPinned), at: 0)
        capUnpinnedItems()
    }

    public mutating func togglePin(_ id: FileShelfItem.ID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isPinned.toggle()
        capUnpinnedItems()
    }

    public mutating func delete(_ id: FileShelfItem.ID) {
        items.removeAll { $0.id == id }
    }

    private mutating func capUnpinnedItems() {
        var unpinnedSeen = 0
        items = items.filter { item in
            if item.isPinned {
                return true
            }
            unpinnedSeen += 1
            return unpinnedSeen <= limit
        }
    }
}
