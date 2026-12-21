import AppKit
import SwiftUI
import Testing
@testable import NotchCommandCenter
import NotchCommandCenterCore

extension MouseDrivenTests {
    @MainActor
    @Suite("Clipboard sidebar drag", .serialized)
    struct ClipboardSidebarDragTests {
        /// The sidebar in a real panel off screen, driven by mouse events.
        @MainActor
        private final class Stage {
            let pasteboard = NSPasteboard.withUniqueName()
            let model: AppModel
            let state = ClipboardSidebarState()
            let panel: ClipboardSidebarPanel

            init(_ texts: [String]) {
                model = AppModel.preview(settings: .default, pasteboard: pasteboard)
                for text in texts.reversed() { model.clipboard.record(text, requireMonitoringEnabled: false) }
                panel = ClipboardSidebarPanel(
                    contentRect: NSRect(x: -4000, y: -4000, width: 360, height: 700),
                    styleMask: [.borderless, .nonactivatingPanel],
                    backing: .buffered,
                    defer: false
                )
                panel.isReleasedWhenClosed = false
            }

            func show() async throws {
                let host = NSHostingView(rootView: ClipboardSidebarView(model: model, state: state, close: {}))
                host.sizingOptions = []
                panel.contentView = host
                panel.orderFrontRegardless()
                try await Task.sleep(for: .milliseconds(400))
            }

            func close() {
                panel.orderOut(nil)
                pasteboard.releaseGlobally()
            }

            func id(_ text: String) throws -> ClipboardEntry.ID {
                try #require(model.clipboard.history.entries.first { $0.text == text }).id
            }

            func items(_ id: ClipboardEntry.ID) -> [String] {
                model.clipboard.history.entries.first { $0.id == id }?.content.groupItems.map(\.displayText) ?? []
            }

            func send(_ type: NSEvent.EventType, _ point: CGPoint) async throws {
                panel.sendEvent(try #require(NSEvent.mouseEvent(
                    with: type,
                    location: NSPoint(x: point.x, y: 700 - point.y),
                    modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: panel.windowNumber,
                    context: nil,
                    eventNumber: 1,
                    clickCount: 1,
                    pressure: 1
                )))
                try await Task.sleep(for: .milliseconds(40))
            }

            /// Presses at `start` and moves to `end`, still holding.
            func drag(from start: CGRect, to end: CGRect) async throws {
                try await send(.leftMouseDown, CGPoint(x: start.midX, y: start.midY))
                for step in 1...5 {
                    let t = CGFloat(step) / 5
                    try await send(.leftMouseDragged, CGPoint(
                        x: start.midX + (end.midX - start.midX) * t,
                        y: start.midY + (end.midY - start.midY) * t
                    ))
                }
            }
        }

        @Test("dragging one row onto another in the sidebar makes a group, and copies nothing")
        func dragRowOntoRow() async throws {
            let stage = Stage(["男", "38", "运营"])
            defer { stage.close() }
            let before = stage.pasteboard.changeCount
            try await stage.show()
            let source = try stage.id("38"), target = try stage.id("男")

            let end = try #require(stage.state.frame(of: target))
            try await stage.drag(from: try #require(stage.state.frame(of: source)), to: end)
            #expect(stage.state.dragged == .entry(source))
            #expect(stage.state.dropTargetID == target)
            try await stage.send(.leftMouseUp, CGPoint(x: end.midX, y: end.midY))
            try await Task.sleep(for: .milliseconds(100))

            #expect(stage.state.dragged == nil)
            #expect(stage.model.clipboard.history.currentGroup?.id == target)
            #expect(stage.items(target) == ["男", "38"])
            #expect(stage.state.expandedGroups.isEmpty)
            #expect(stage.state.flashedGroupID == target)
            #expect(stage.pasteboard.changeCount == before)
        }

        @Test("dragging an item to another group moves only it; that group opens for it, then closes")
        func dragItemBetweenGroups() async throws {
            let stage = Stage(["a", "b", "c", "d", "e"])
            defer { stage.close() }
            let clipboard = stage.model.clipboard
            let first = try stage.id("a"), second = try stage.id("d")
            for text in ["b", "c"] { clipboard.combine(try stage.id(text), onto: first) }
            clipboard.combine(try stage.id("e"), onto: second)
            stage.state.expandedGroups = [first]
            try await stage.show()
            let before = stage.pasteboard.changeCount

            let start = try #require(stage.state.frame(ofItem: "b#1", in: first))
            let end = try #require(stage.state.frame(of: second))
            try await stage.drag(from: start, to: end)
            #expect(stage.state.dragged == .item("b#1", group: first))
            #expect(stage.state.dropTargetID == second)
            try await Task.sleep(for: .milliseconds(400))
            #expect(stage.state.expandedGroups == [first, second])
            try await stage.send(.leftMouseUp, CGPoint(x: end.midX, y: end.midY))
            try await Task.sleep(for: .milliseconds(100))

            #expect(stage.items(first) == ["a", "c"])
            #expect(stage.items(second) == ["d", "e", "b"])
            #expect(stage.pasteboard.changeCount == before)
            try await Task.sleep(for: .milliseconds(1300))
            #expect(stage.state.expandedGroups == [first])
        }

        @Test("a drop only counts on another row in view, or on a group in the tray")
        func dropTargets() {
            let state = ClipboardSidebarState()
            let a = UUID(), b = UUID(), hidden = UUID(), group = UUID()
            state.listFrame = CGRect(x: 0, y: 100, width: 300, height: 200)
            state.setFrame(CGRect(x: 0, y: 100, width: 300, height: 40), of: .init(entry: a, isPinned: false))
            state.setFrame(CGRect(x: 0, y: 140, width: 300, height: 40), of: .init(entry: b, isPinned: false))
            state.setFrame(CGRect(x: 0, y: 320, width: 300, height: 40), of: .init(entry: hidden, isPinned: false))
            let start = CGPoint(x: 50, y: 110)

            state.dragMoved(from: start, to: CGPoint(x: 50, y: 150), groups: [group])
            #expect(state.dragged == .entry(a))
            #expect(state.trayGroupIDs == [group])
            #expect(state.dropTargetID == b)
            state.dragMoved(from: start, to: start, groups: [group])
            #expect(state.dropTargetID == nil)
            state.dragMoved(from: start, to: CGPoint(x: 50, y: 330), groups: [group])
            #expect(state.dropTargetID == nil)

            // The tray lies over the rows.
            state.trayFrames[group] = CGRect(x: 0, y: 140, width: 300, height: 30)
            state.dragMoved(from: start, to: CGPoint(x: 50, y: 150), groups: [group])
            #expect(state.dropTargetID == group)
            let drop = state.endDrag()
            #expect(drop?.source == .entry(a))
            #expect(drop?.target == group)
            #expect(state.dragged == nil)

            // Put away in the middle of a drag, it stays cancelled.
            state.dragMoved(from: start, to: CGPoint(x: 50, y: 150), groups: [])
            state.cancelDrag()
            state.dragMoved(from: start, to: CGPoint(x: 50, y: 155), groups: [])
            #expect(state.dragged == nil)
            #expect(state.endDrag() == nil)
        }

        @Test("a group itself cannot be dragged, and its items cannot be dropped back on it")
        func groupsAreNotDragged() {
            let state = ClipboardSidebarState()
            let group = UUID(), other = UUID()
            state.listFrame = CGRect(x: 0, y: 0, width: 300, height: 300)
            state.setFrame(CGRect(x: 0, y: 0, width: 300, height: 120), of: .init(entry: group, isPinned: true))
            state.setFrame(CGRect(x: 0, y: 120, width: 300, height: 40), of: .init(entry: other, isPinned: false))
            state.setFrame(CGRect(x: 0, y: 44, width: 300, height: 32), ofItem: "x#1", in: group)

            let header = CGPoint(x: 50, y: 20)
            state.dragMoved(from: header, to: CGPoint(x: 50, y: 130), groups: [group])
            #expect(state.dragged == nil)
            #expect(state.endDrag() == nil)

            let item = CGPoint(x: 50, y: 60)
            state.dragMoved(from: item, to: CGPoint(x: 50, y: 100), groups: [group])
            #expect(state.dragged == .item("x#1", group: group))
            #expect(state.dropTargetID == nil)
            state.dragMoved(from: item, to: CGPoint(x: 50, y: 130), groups: [group])
            #expect(state.dropTargetID == other)
        }

        @Test("a name being typed is kept when the sidebar goes away")
        func renaming() {
            let pasteboard = NSPasteboard.withUniqueName()
            defer { pasteboard.releaseGlobally() }
            let clipboard = AppModel.preview(settings: .default, pasteboard: pasteboard).clipboard
            for text in ["38", "男"] { clipboard.record(text, requireMonitoringEnabled: false) }
            let ids = clipboard.history.entries.map(\.id)
            clipboard.combine(ids[1], onto: ids[0])
            let state = ClipboardSidebarState()

            state.startRenaming(clipboard.history.entries[0])
            #expect(state.isBusy)
            state.nameDraft = "张三"
            state.finishRenaming(in: clipboard)
            #expect(clipboard.history.entries[0].groupName == "张三")
            #expect(!state.isBusy)

            state.startRenaming(clipboard.history.entries[0])
            #expect(state.nameDraft == "张三")
            state.nameDraft = "someone else"
            state.cancelRenaming()
            state.finishRenaming(in: clipboard)
            #expect(clipboard.history.entries[0].groupName == "张三")
        }

        @Test("only text that does not fit its row gets a preview")
        func previewWhenCut() {
            func isCut(_ text: String) -> Bool {
                ClipboardEntryText.isCut(.text(text), width: 200, lineLimit: 2)
            }
            #expect(!isCut("short"))
            #expect(!isCut("two\nlines"))
            #expect(isCut("three\nlines\nhere"))
            #expect(isCut(String(repeating: "很长的内容", count: 20)))
        }
    }
}
