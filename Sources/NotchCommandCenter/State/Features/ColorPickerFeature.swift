import AppKit
import Foundation
import NotchCommandCenterCore
import Observation

@MainActor
@Observable
final class ColorPickerFeature {
    private(set) var history: ColorHistory

    private let store: ColorHistoryStoring
    private let clipboard: ClipboardFeature

    init(store: ColorHistoryStoring, clipboard: ClipboardFeature, limit: Int = 12) {
        self.store = store
        self.clipboard = clipboard
        self.history = store.load(limit: limit)
    }

    func record(_ color: PickedColor) {
        history.record(color)
        store.save(history)
    }

    func copy(_ color: PickedColor) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(color.hex, forType: .string)
        clipboard.record(color.hex, requireMonitoringEnabled: false)
    }
}
