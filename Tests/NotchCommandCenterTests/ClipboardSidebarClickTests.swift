import AppKit
import SwiftUI
import Testing
@testable import NotchCommandCenter
import NotchCommandCenterCore

extension MouseDrivenTests {
    @MainActor
    @Suite("Clipboard sidebar click", .serialized)
    struct ClipboardSidebarClickTests {
        private final class TapCounter { var count = 0 }

        /// A private pasteboard, so the tests never touch the user's clipboard.
        private func makeFeature(_ pasteboard: NSPasteboard) -> ClipboardFeature {
            var settings = AppSettings.default
            settings.clipboardMonitoringEnabled = true
            return ClipboardFeature(
                store: MemoryClipboardStore(),
                policy: ClipboardRecordingPolicy(settings: settings),
                diagnostics: DiagnosticsFeature(),
                pasteboard: pasteboard
            )
        }

        @Test("the first click on a sidebar without focus already counts")
        func firstClickReachesTheRow() async throws {
            let taps = TapCounter()
            let panel = ClipboardSidebarPanel(
                contentRect: NSRect(x: -4000, y: -4000, width: 200, height: 200),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isReleasedWhenClosed = false
            panel.contentView = NSHostingView(rootView: ScrollView {
                Color.red.frame(width: 200, height: 200)
                    .contentShape(Rectangle())
                    .onTapGesture { taps.count += 1 }
            })
            panel.orderFrontRegardless()
            defer { panel.orderOut(nil) }
            try await Task.sleep(for: .milliseconds(200))
            #expect(!panel.isKeyWindow)

            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let event = try #require(NSEvent.mouseEvent(
                    with: type,
                    location: NSPoint(x: 100, y: 100),
                    modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: panel.windowNumber,
                    context: nil,
                    eventNumber: 1,
                    clickCount: 1,
                    pressure: 1
                ))
                panel.sendEvent(event)
                try await Task.sleep(for: .milliseconds(60))
            }
            try await Task.sleep(for: .milliseconds(300))
            #expect(taps.count == 1)
        }

        @Test("copying an entry leaves its row where it was clicked")
        func copyKeepsTheRowInPlace() {
            let pasteboard = NSPasteboard.withUniqueName()
            defer { pasteboard.releaseGlobally() }
            let clipboard = makeFeature(pasteboard)
            clipboard.record("older")
            clipboard.record("newer")
            let before = clipboard.history.entries

            clipboard.copy(before[1])

            #expect(pasteboard.string(forType: .string) == "older")
            #expect(clipboard.history.entries == before)

            clipboard.moveToFront(before[1].id)
            #expect(clipboard.history.entries.map(\.id) == [before[1].id, before[0].id])
        }

        @Test("the monitor does not record what the sidebar copied")
        func monitorSkipsOwnCopy() throws {
            let pasteboard = NSPasteboard.withUniqueName()
            defer { pasteboard.releaseGlobally() }
            let clipboard = makeFeature(pasteboard)
            clipboard.record("older")
            clipboard.record("newer")
            let before = clipboard.history.entries
            let monitor = ClipboardMonitor(clipboard: clipboard, pasteboard: pasteboard)

            clipboard.copy(before[1])
            monitor.poll()
            #expect(clipboard.history.entries == before)

            pasteboard.clearContents()
            pasteboard.setString("from another app", forType: .string)
            monitor.poll()
            #expect(clipboard.history.entries.first?.text == "from another app")
        }
    }
}
