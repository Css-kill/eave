import AppKit
import Foundation
import NotchCommandCenterCore
import Observation

/// The parts of the app settings that decide whether a clipboard change is
/// recorded. Pushed in by `AppModel` whenever settings change.
struct ClipboardRecordingPolicy: Equatable {
    var monitoringEnabled: Bool
    var protectSensitiveContent: Bool

    init(settings: AppSettings) {
        monitoringEnabled = settings.clipboardMonitoringEnabled
        protectSensitiveContent = settings.protectSensitiveClipboardContent
    }
}

/// Clipboard history state and persistence. Shared by every surface that
/// shows the history.
@MainActor
@Observable
final class ClipboardFeature {
    private(set) var history: ClipboardHistory
    @ObservationIgnored var policy: ClipboardRecordingPolicy

    /// The pasteboard's change count after our own last copy, so the monitor
    /// does not record it as something new.
    @ObservationIgnored private(set) var ownChangeCount: Int?

    /// Called with the numbers in use whenever they change.
    @ObservationIgnored var pinSlotsDidChange: ((Set<Int>) -> Void)?
    @ObservationIgnored private var reportedPinSlots: Set<Int> = []
    /// Called when the first group comes or the last one goes.
    @ObservationIgnored var hasGroupsDidChange: ((Bool) -> Void)?
    @ObservationIgnored private var reportedHasGroups = false
    /// The user's own clipboard while an entry is there only to be pasted.
    @ObservationIgnored private var setAsideItems: [[NSPasteboard.PasteboardType: Data]]?

    /// Where each group's shortcut has got to: the item it copies next.
    private var nextGroupItem: [ClipboardEntry.ID: Int] = [:]

    var pinSlots: Set<Int> { Set(history.entries.compactMap(\.pinSlot)) }
    var hasGroups: Bool { history.entries.contains(where: \.isGroup) }

    private let pasteboard: NSPasteboard
    private let store: ClipboardStoring
    private let diagnostics: DiagnosticsFeature

    init(
        store: ClipboardStoring,
        policy: ClipboardRecordingPolicy,
        diagnostics: DiagnosticsFeature,
        pasteboard: NSPasteboard = .general,
        limit: Int = 500,
        imageLimit: Int = 60
    ) {
        self.pasteboard = pasteboard
        self.store = store
        self.policy = policy
        self.diagnostics = diagnostics
        var history = store.load(limit: limit)
        history.imageLimit = imageLimit
        history.fillPinSlots()
        self.history = history
        reportedPinSlots = pinSlots
        reportedHasGroups = hasGroups
    }

    func record(_ text: String, requireMonitoringEnabled: Bool = true) {
        guard !requireMonitoringEnabled || policy.monitoringEnabled else { return }
        guard ClipboardPrivacyFilter.shouldRecord(text, protectSensitiveContent: policy.protectSensitiveContent) else {
            diagnostics.addOrReplace(
                DiagnosticItem(
                    name: ProductText.text(.featureClipboard),
                    status: .ok,
                    detail: ProductText.text(.diagnosticClipboardSkippedSensitive)
                )
            )
            return
        }
        history.record(text)
        persist()
    }

    func recordImage(_ image: ClipboardImageContent, requireMonitoringEnabled: Bool = true) {
        guard !requireMonitoringEnabled || policy.monitoringEnabled else { return }
        history.recordImage(image)
        persist()
    }

    func recordFiles(_ urls: [URL], requireMonitoringEnabled: Bool = true) {
        guard !requireMonitoringEnabled || policy.monitoringEnabled else { return }
        history.recordFiles(urls)
        persist()
    }

    func togglePin(_ id: ClipboardEntry.ID) {
        history.togglePin(id)
        persist()
    }

    func combine(_ sourceID: ClipboardEntry.ID, onto targetID: ClipboardEntry.ID) {
        history.combine(sourceID, onto: targetID)
        persist()
    }

    func moveGroupItem(at position: Int, from sourceID: ClipboardEntry.ID, onto targetID: ClipboardEntry.ID) {
        history.moveGroupItem(at: position, from: sourceID, onto: targetID)
        nextGroupItem[sourceID] = nil
        persist()
    }

    /// Makes it the group the shortcut gives items from, starting at the first.
    func useGroup(_ id: ClipboardEntry.ID) {
        history.useGroup(id)
        nextGroupItem[id] = nil
        persist()
    }

    /// Where the item is that a group's shortcut copies next.
    func nextItemPosition(in id: ClipboardEntry.ID) -> Int {
        nextGroupItem[id] ?? 0
    }

    func renameGroup(_ id: ClipboardEntry.ID, to name: String) {
        history.renameGroup(id, to: name)
        persist()
    }

    func moveGroupItem(in id: ClipboardEntry.ID, from: Int, to: Int) {
        history.moveGroupItem(in: id, from: from, to: to)
        nextGroupItem[id] = nil
        persist()
    }

    func removeGroupItem(at position: Int, from id: ClipboardEntry.ID) {
        history.removeGroupItem(at: position, from: id)
        nextGroupItem[id] = nil
        persist()
    }

    func ungroup(_ id: ClipboardEntry.ID) {
        history.ungroup(id)
        nextGroupItem[id] = nil
        persist()
    }

    func delete(_ id: ClipboardEntry.ID) {
        history.delete(id)
        persist()
    }

    func clear() {
        history.clear()
        persist()
    }

    func clearUnpinned() {
        history.clearUnpinned()
        persist()
    }

    /// Puts an entry back on the pasteboard. The history is left as it is, so
    /// the clicked row stays put to confirm the copy; `moveToFront` follows.
    ///
    /// Returns false, leaving the pasteboard alone, when the entry's files
    /// have since been moved or deleted.
    @discardableResult
    func copy(_ entry: ClipboardEntry) -> Bool {
        copy(entry.content)
    }

    func copy(_ content: ClipboardContent) -> Bool {
        guard write(content) else { return false }
        setAsideItems = nil
        return true
    }

    /// Copies one item of a group and makes the group current, its shortcut
    /// carrying on from the next item.
    @discardableResult
    func copyGroupItem(at position: Int, of id: ClipboardEntry.ID) -> Bool {
        guard
            let items = history.entries.first(where: { $0.id == id })?.content.groupItems,
            items.indices.contains(position),
            write(items[position])
        else { return false }
        setAsideItems = nil
        useGroup(id)
        nextGroupItem[id] = (position + 1) % items.count
        return true
    }

    /// Copies a whole group as one row or column of spreadsheet cells.
    @discardableResult
    func copyGroup(_ entry: ClipboardEntry, asColumn: Bool) -> Bool {
        guard let text = entry.content.tableText(separator: asColumn ? "\n" : "\t"), write(.text(text)) else { return false }
        setAsideItems = nil
        return true
    }

    /// The item a group's shortcut is up to, moving on to the next and back
    /// to the first after the last.
    func takeNextGroupItem(of entry: ClipboardEntry) -> (content: ClipboardContent, step: ClipboardGroupStep)? {
        guard case .group(let items) = entry.content, !items.isEmpty else { return nil }
        let position = (nextGroupItem[entry.id] ?? 0) % items.count
        nextGroupItem[entry.id] = (position + 1) % items.count
        let item = items[position]
        let step = ClipboardGroupStep(
            text: item.displayText,
            position: position + 1,
            count: items.count,
            groupName: entry.groupName
        )
        return (item, step)
    }

    /// Puts an entry on the pasteboard just to be pasted, setting aside what
    /// was there for `restorePasteboard`.
    func copyTemporarily(_ content: ClipboardContent) -> Bool {
        // Right after another paste the pasteboard still holds that entry.
        let isStillOurs = setAsideItems != nil && pasteboard.changeCount == ownChangeCount
        let items = isStillOurs ? setAsideItems : (pasteboard.pasteboardItems ?? []).map { item in
            item.types.reduce(into: [:]) { $0[$1] = item.data(forType: $1) }
        }
        guard write(content) else { return false }
        setAsideItems = items
        return true
    }

    /// Puts back what `copyTemporarily` set aside, unless something else has
    /// been copied since.
    func restorePasteboard() {
        defer { setAsideItems = nil }
        guard let setAsideItems, pasteboard.changeCount == ownChangeCount else { return }
        pasteboard.clearContents()
        pasteboard.writeObjects(setAsideItems.map { contents in
            let item = NSPasteboardItem()
            for (type, data) in contents { item.setData(data, forType: type) }
            return item
        })
        ownChangeCount = pasteboard.changeCount
    }

    private func write(_ content: ClipboardContent) -> Bool {
        if case .files(let urls) = content,
           !urls.allSatisfy({ FileManager.default.fileExists(atPath: $0.path) }) {
            return false
        }
        if case .group = content {
            guard let row = content.tableText(separator: "\t") else { return false }
            return write(.text(row))
        }
        pasteboard.clearContents()
        switch content {
        case .group:
            break
        case .text(let text):
            pasteboard.setString(text, forType: .string)
        case .image(let image):
            pasteboard.setData(image.pngData, forType: .png)
        case .files(let urls):
            // Like Finder: the file, plus its name for plain text fields.
            pasteboard.writeObjects(urls.map { url in
                let item = NSPasteboardItem()
                item.setString(url.absoluteString, forType: .fileURL)
                item.setString(url.lastPathComponent, forType: .string)
                return item
            })
        }
        ownChangeCount = pasteboard.changeCount
        return true
    }

    func moveToFront(_ id: ClipboardEntry.ID) {
        history.moveToFront(id)
        persist()
    }

    private func persist() {
        store.save(history)
        if hasGroups != reportedHasGroups {
            reportedHasGroups = hasGroups
            hasGroupsDidChange?(reportedHasGroups)
        }
        guard pinSlots != reportedPinSlots else { return }
        reportedPinSlots = pinSlots
        pinSlotsDidChange?(reportedPinSlots)
    }
}
