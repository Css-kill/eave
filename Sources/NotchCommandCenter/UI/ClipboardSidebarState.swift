import NotchCommandCenterCore
import Observation
import SwiftUI

/// What the sidebar's view and its controller share. The controller goes back
/// to the first page each time the sidebar opens.
@MainActor
@Observable
final class ClipboardSidebarState {
    /// A row on screen. Pinning or grouping makes it a new one, as a row
    /// moving between sections would keep showing what it did before.
    struct RowID: Hashable {
        let entry: ClipboardEntry.ID
        let isPinned: Bool
    }

    static let perPage = 50
    var pageIndex = 0
    /// Whether pinned entries can be pasted directly.
    var canPasteDirectly = true
    /// Stays out while working in another app, to read an entry from, until
    /// it is closed.
    var isKeptOpen = false
    /// Groups start out closed each time the sidebar opens.
    var expandedGroups: Set<ClipboardEntry.ID> = []
    /// The group something was just dropped on, lit up for a moment.
    private(set) var flashedGroupID: ClipboardEntry.ID?

    /// In the middle of something a wandering pointer should not end.
    var isBusy: Bool { dragged != nil || renamingID != nil }

    func flashGroup(_ id: ClipboardEntry.ID) {
        flashedGroupID = id
        Task {
            try? await Task.sleep(for: .milliseconds(700))
            if flashedGroupID == id { flashedGroupID = nil }
        }
    }

    // MARK: Naming a group

    private(set) var renamingID: ClipboardEntry.ID?
    var nameDraft = ""

    func startRenaming(_ group: ClipboardEntry) {
        nameDraft = group.groupName ?? ""
        renamingID = group.id
    }

    func finishRenaming(in clipboard: ClipboardFeature) {
        guard let id = renamingID else { return }
        renamingID = nil
        clipboard.renameGroup(id, to: nameDraft)
    }

    func cancelRenaming() {
        renamingID = nil
    }

    // MARK: Dragging a row onto another

    /// What can be dragged: an entry, or one item of a group by its identity
    /// there. A group stays where it is.
    enum DragSource: Hashable {
        case entry(ClipboardEntry.ID)
        case item(String, group: ClipboardEntry.ID)

        /// The row it comes from, which is no place to drop it.
        var rowID: ClipboardEntry.ID {
            switch self {
            case .entry(let id), .item(_, let id): id
            }
        }
    }

    private(set) var dragged: DragSource?
    private(set) var dropTargetID: ClipboardEntry.ID?
    private(set) var dragLocation: CGPoint = .zero
    /// Groups out of view when the drag began, offered above the list.
    private(set) var trayGroupIDs: [ClipboardEntry.ID] = []

    /// All in the window's coordinates, like the drag itself.
    @ObservationIgnored var listFrame: CGRect = .zero
    @ObservationIgnored var trayFrames: [ClipboardEntry.ID: CGRect] = [:]
    @ObservationIgnored private var rowFrames: [RowID: CGRect] = [:]
    @ObservationIgnored private var itemFrames: [DragSource: CGRect] = [:]
    @ObservationIgnored private var dragStart: CGPoint?
    @ObservationIgnored private var groupIDs: Set<ClipboardEntry.ID> = []
    /// Groups opened by dragging over them, to be closed again.
    @ObservationIgnored private var openedGroups: Set<ClipboardEntry.ID> = []
    @ObservationIgnored private var openTask: Task<Void, Never>?
    @ObservationIgnored private var closeTask: Task<Void, Never>?
    /// Where a drag began that has been turned down or called off.
    @ObservationIgnored private var ignoredStart: CGPoint?

    private static let trayLimit = 5
    /// Long enough to pass over a group without opening it.
    private static let openDelay: Duration = .milliseconds(180)
    /// Leaves time to see the new item in its place.
    private static let closeDelay: Duration = .milliseconds(1100)

    func setFrame(_ frame: CGRect?, of row: RowID) {
        rowFrames[row] = frame
    }

    func frame(of id: ClipboardEntry.ID) -> CGRect? {
        rowFrames.first { $0.key.entry == id }?.value
    }

    func setFrame(_ frame: CGRect?, ofItem item: String, in group: ClipboardEntry.ID) {
        itemFrames[.item(item, group: group)] = frame
    }

    func frame(ofItem item: String, in group: ClipboardEntry.ID) -> CGRect? {
        itemFrames[.item(item, group: group)]
    }

    /// `groups` are all groups there are.
    func dragMoved(from start: CGPoint, to location: CGPoint, groups: [ClipboardEntry.ID]) {
        guard start != ignoredStart else { return }
        if dragged == nil {
            groupIDs = Set(groups)
            guard let source = source(at: start) else {
                ignoredStart = start
                return
            }
            closeTask?.cancel()
            trayGroupIDs = Array(groups.filter { $0 != source.rowID && !isInView($0) }.prefix(Self.trayLimit))
            dragged = source
            dragStart = start
        }
        dragLocation = location
        let target = trayFrames.first { $0.value.contains(location) }?.key ?? row(at: location)
        let newTarget = target == dragged?.rowID ? nil : target
        if newTarget != dropTargetID {
            dropTargetID = newTarget
            openTargetSoon()
        }
    }

    /// Opens a group held over, to show where the drop goes. It stays open
    /// until the drag is over, so the rows do not shift under the pointer.
    private func openTargetSoon() {
        openTask?.cancel()
        guard let id = dropTargetID, groupIDs.contains(id), !trayGroupIDs.contains(id), !expandedGroups.contains(id) else { return }
        openTask = Task {
            try? await Task.sleep(for: Self.openDelay)
            guard !Task.isCancelled, dropTargetID == id else { return }
            openedGroups.insert(id)
            withAnimation(NotchMotion.animation(.surfaceResize)) {
                _ = expandedGroups.insert(id)
            }
        }
    }

    private func closeOpenedGroups(after delay: Duration) {
        guard !openedGroups.isEmpty else { return }
        closeTask?.cancel()
        closeTask = Task {
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            withAnimation(NotchMotion.animation(.surfaceResize)) {
                expandedGroups.subtract(openedGroups)
            }
            openedGroups = []
        }
    }

    /// What was dropped on what, if it was dropped on anything.
    func endDrag() -> (source: DragSource, target: ClipboardEntry.ID)? {
        defer {
            reset()
            ignoredStart = nil
        }
        let didDrop = dragged != nil && dropTargetID != nil
        closeOpenedGroups(after: didDrop ? Self.closeDelay : .zero)
        guard let dragged, let dropTargetID else { return nil }
        return (dragged, dropTargetID)
    }

    /// Calls off the drag under way; the rest of its movement is ignored.
    func cancelDrag() {
        guard dragged != nil else { return }
        ignoredStart = dragStart
        closeOpenedGroups(after: .zero)
        reset()
    }

    private func reset() {
        openTask?.cancel()
        dragged = nil
        dropTargetID = nil
        trayGroupIDs = []
        trayFrames = [:]
    }

    private func source(at point: CGPoint) -> DragSource? {
        guard let id = row(at: point) else { return nil }
        guard groupIDs.contains(id) else { return .entry(id) }
        return itemFrames.first { $0.key.rowID == id && $0.value.contains(point) }?.key
    }

    private func row(at point: CGPoint) -> ClipboardEntry.ID? {
        guard listFrame.contains(point) else { return nil }
        return rowFrames.first { $0.value.contains(point) }?.key.entry
    }

    private func isInView(_ id: ClipboardEntry.ID) -> Bool {
        frame(of: id)?.intersects(listFrame) ?? false
    }
}
