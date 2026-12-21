import AppKit
import Foundation
import NotchCommandCenterCore
import Observation

@MainActor
@Observable
final class FileShelfFeature {
    private(set) var shelf: FileShelf

    private let store: FileShelfStoring

    init(store: FileShelfStoring, limit: Int = 12) {
        self.store = store
        self.shelf = store.load(limit: limit)
    }

    func add(_ url: URL) {
        shelf.add(url)
        store.save(shelf)
    }

    func add(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        urls.forEach { shelf.add($0) }
        store.save(shelf)
    }

    func togglePin(_ id: FileShelfItem.ID) {
        shelf.togglePin(id)
        store.save(shelf)
    }

    func delete(_ id: FileShelfItem.ID) {
        shelf.delete(id)
        store.save(shelf)
    }

    func reveal(_ item: FileShelfItem) {
        NSWorkspace.shared.activateFileViewerSelecting([item.url])
    }

    func chooseFiles() {
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.message = "Choose files or folders to keep in the notch shelf."
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.canCreateDirectories = false
        panel.begin { [weak self] response in
            guard response == .OK else { return }
            Task { @MainActor in
                self?.add(panel.urls)
            }
        }
    }
}
