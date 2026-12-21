import AppKit
import Foundation
import Observation
@testable import NotchCommandCenter
import NotchCommandCenterCore

final class MemorySettingsStore: SettingsStoring {
    private var settings: AppSettings

    init(settings: AppSettings) {
        self.settings = settings
    }

    func load() -> AppSettings {
        settings
    }

    func save(_ settings: AppSettings) {
        self.settings = settings
    }
}

final class MemoryClipboardStore: ClipboardStoring {
    private var history = ClipboardHistory(limit: 30)

    func load(limit: Int) -> ClipboardHistory {
        history.limit = limit
        return history
    }

    func save(_ history: ClipboardHistory) {
        self.history = history
    }
}

final class MemoryFileShelfStore: FileShelfStoring {
    private var shelf = FileShelf(limit: 12)

    func load(limit: Int) -> FileShelf {
        shelf.limit = limit
        return shelf
    }

    func save(_ shelf: FileShelf) {
        self.shelf = shelf
    }
}

final class MemoryColorHistoryStore: ColorHistoryStoring {
    private var history = ColorHistory(limit: 12)

    func load(limit: Int) -> ColorHistory {
        history.limit = limit
        return history
    }

    func save(_ history: ColorHistory) {
        self.history = history
    }
}

extension AppModel {
    static func preview(settings: AppSettings, pasteboard: NSPasteboard = .general) -> AppModel {
        AppModel(
            settingsStore: MemorySettingsStore(settings: settings),
            clipboardStore: MemoryClipboardStore(),
            fileShelfStore: MemoryFileShelfStore(),
            colorHistoryStore: MemoryColorHistoryStore(),
            pasteboard: pasteboard
        )
    }
}

/// Reports whether `action` invalidates an observer that read the properties
/// touched by `read` — i.e. whether a SwiftUI view reading them would be
/// asked to re-render.
@MainActor
func invalidates(_ action: () -> Void, observerReading read: () -> Void) -> Bool {
    let invalidated = InvalidationFlag()
    withObservationTracking(read) {
        invalidated.set()
    }
    action()
    return invalidated.value
}

private final class InvalidationFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var isSet = false

    var value: Bool {
        lock.lock()
        defer { lock.unlock() }
        return isSet
    }

    func set() {
        lock.lock()
        isSet = true
        lock.unlock()
    }
}
