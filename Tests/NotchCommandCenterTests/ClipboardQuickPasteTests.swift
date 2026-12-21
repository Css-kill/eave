import AppKit
import Testing
@testable import NotchCommandCenter
import NotchCommandCenterCore

@MainActor
@Suite("Clipboard quick paste")
struct ClipboardQuickPasteTests {
    private final class Recorder {
        var pasted: [String?] = []
        var firstTimes: [Bool] = []
        var app: String? = "app.one"
        var failures = 0
        var steps: [ClipboardGroupStep] = []
        var isTrusted = true
    }

    private func make(_ pasteboard: NSPasteboard, _ recorder: Recorder) -> (ClipboardFeature, ClipboardQuickPaster, ClipboardMonitor) {
        var settings = AppSettings.default
        settings.clipboardMonitoringEnabled = true
        let clipboard = ClipboardFeature(
            store: MemoryClipboardStore(),
            policy: ClipboardRecordingPolicy(settings: settings),
            diagnostics: DiagnosticsFeature(),
            pasteboard: pasteboard
        )
        let monitor = ClipboardMonitor(clipboard: clipboard, pasteboard: pasteboard)
        let paster = ClipboardQuickPaster(
            clipboard: clipboard,
            restoreDelay: .milliseconds(50),
            isTrusted: { recorder.isTrusted },
            frontmostApp: { recorder.app },
            requestTrust: { recorder.firstTimes.append($0) },
            sendPaste: { recorder.pasted.append(pasteboard.string(forType: .string)) },
            reportFailure: { recorder.failures += 1 },
            reportStep: { recorder.steps.append($0) },
            willPaste: { monitor.poll() }
        )
        return (clipboard, paster, monitor)
    }

    private func pin(_ texts: [String], in clipboard: ClipboardFeature) {
        for text in texts {
            clipboard.record(text)
            clipboard.togglePin(clipboard.history.entries[0].id)
        }
    }

    @Test("pastes the numbered entry, then puts the old clipboard back with all its formats")
    func pastesAndRestores() async {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let recorder = Recorder()
        let (clipboard, paster, monitor) = make(pasteboard, recorder)
        pin(["mail", "address"], in: clipboard)
        pasteboard.clearContents()
        pasteboard.setString("mine", forType: .string)
        pasteboard.setString("<b>mine</b>", forType: .html)

        await paster.paste(slot: 2)?.value

        #expect(recorder.pasted == ["address"])
        #expect(pasteboard.string(forType: .string) == "mine")
        #expect(pasteboard.string(forType: .html) == "<b>mine</b>")
        // What was just copied still makes the history, once; the paste does not.
        monitor.poll()
        #expect(clipboard.history.entries.map(\.text) == ["mine", "address", "mail"])
    }

    @Test("two quick pastes in a row still give back the original clipboard")
    func consecutivePastes() async {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let recorder = Recorder()
        let (clipboard, paster, _) = make(pasteboard, recorder)
        pin(["mail", "address"], in: clipboard)
        pasteboard.clearContents()
        pasteboard.setString("mine", forType: .string)

        let first = paster.paste(slot: 1)
        let second = paster.paste(slot: 2)
        await first?.value
        await second?.value

        #expect(recorder.pasted.last == "address")
        #expect(pasteboard.string(forType: .string) == "mine")
    }

    @Test("something copied right after the paste is not overwritten")
    func newCopyWins() async {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let recorder = Recorder()
        let (clipboard, _, _) = make(pasteboard, recorder)
        pin(["mail"], in: clipboard)
        pasteboard.clearContents()
        pasteboard.setString("mine", forType: .string)

        #expect(clipboard.copyTemporarily(clipboard.history.entries[0].content))
        pasteboard.clearContents()
        pasteboard.setString("newer", forType: .string)
        clipboard.restorePasteboard()
        #expect(pasteboard.string(forType: .string) == "newer")

        // The same when the new copy came from the sidebar.
        #expect(clipboard.copyTemporarily(clipboard.history.entries[0].content))
        clipboard.copy(clipboard.history.entries[0])
        clipboard.restorePasteboard()
        #expect(pasteboard.string(forType: .string) == "mail")
    }

    @Test("without permission it copies, leaves it there and explains once per app")
    func withoutPermission() async {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let recorder = Recorder()
        recorder.isTrusted = false
        let (clipboard, paster, _) = make(pasteboard, recorder)
        pin(["mail"], in: clipboard)

        await paster.paste(slot: 1)?.value
        await paster.paste(slot: 1)?.value

        #expect(recorder.pasted.isEmpty)
        recorder.app = "app.two"
        await paster.paste(slot: 1)?.value

        #expect(recorder.firstTimes == [true, false, true])
        #expect(pasteboard.string(forType: .string) == "mail")
    }

    @Test("a missing file reports failure and leaves the clipboard alone")
    func missingFile() async {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let recorder = Recorder()
        let (clipboard, paster, _) = make(pasteboard, recorder)
        clipboard.recordFiles([URL(fileURLWithPath: "/nonexistent/gone.pdf")])
        clipboard.togglePin(clipboard.history.entries[0].id)
        pasteboard.clearContents()
        pasteboard.setString("mine", forType: .string)

        await paster.paste(slot: 1)?.value

        #expect(recorder.failures == 1)
        #expect(recorder.pasted.isEmpty)
        #expect(pasteboard.string(forType: .string) == "mine")
    }

    @Test("shortcuts follow the numbers in use")
    func slotsChange() {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let (clipboard, _, _) = make(pasteboard, Recorder())
        var seen: [Set<Int>] = []
        clipboard.pinSlotsDidChange = { seen.append($0) }

        pin(["a", "b"], in: clipboard)
        clipboard.record("c")
        clipboard.togglePin(clipboard.history.entry(inPinSlot: 1)!.id)
        clipboard.clear()

        #expect(seen == [[1], [1, 2], [2], []])
    }

    @Test("a group's shortcut copies its items in turn, then starts over")
    func groupInTurn() async {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let recorder = Recorder()
        recorder.isTrusted = false
        let (clipboard, paster, _) = make(pasteboard, recorder)
        for text in ["运营", "38", "男"] { clipboard.record(text) }
        let group = clipboard.history.entries[0].id
        for text in ["38", "运营"] {
            clipboard.combine(clipboard.history.entries.first { $0.text == text }!.id, onto: group)
        }

        var copied: [String?] = []
        for _ in 0..<4 {
            await paster.pasteGroup()?.value
            copied.append(pasteboard.string(forType: .string))
        }
        #expect(copied == ["男", "38", "运营", "男"])
        #expect(recorder.steps == [
            ClipboardGroupStep(text: "男", position: 1, count: 3),
            ClipboardGroupStep(text: "38", position: 2, count: 3),
            ClipboardGroupStep(text: "运营", position: 3, count: 3),
            ClipboardGroupStep(text: "男", position: 1, count: 3)
        ])

        // Clicking an item carries on from there.
        #expect(clipboard.copyGroupItem(at: 1, of: group))
        #expect(pasteboard.string(forType: .string) == "38")
        await paster.pasteGroup()?.value
        #expect(pasteboard.string(forType: .string) == "运营")
    }

    @Test("the group shortcut stays with the group picked, until another is")
    func switchingGroups() async {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let recorder = Recorder()
        recorder.isTrusted = false
        let (clipboard, paster, _) = make(pasteboard, recorder)
        var hasGroups: [Bool] = []
        clipboard.hasGroupsDidChange = { hasGroups.append($0) }
        await paster.pasteGroup()?.value
        #expect(recorder.steps.isEmpty)

        for text in ["d", "c", "b", "a"] { clipboard.record(text) }
        func id(_ text: String) -> ClipboardEntry.ID { clipboard.history.entries.first { $0.text == text }!.id }
        let first = id("a"), second = id("c")
        clipboard.combine(id("b"), onto: first)
        clipboard.combine(id("d"), onto: second)
        clipboard.useGroup(first)

        func next() async -> String? {
            await paster.pasteGroup()?.value
            return pasteboard.string(forType: .string)
        }
        #expect(await next() == "a")
        #expect(clipboard.nextItemPosition(in: first) == 1)
        #expect(await next() == "b")
        #expect(await next() == "a")
        clipboard.useGroup(second)
        #expect(await next() == "c")
        // Picked again, a group starts from its first item.
        clipboard.useGroup(first)
        #expect(await next() == "a")
        // Copying from a group picks it too.
        #expect(clipboard.copyGroupItem(at: 0, of: second))
        #expect(await next() == "d")

        clipboard.delete(first)
        clipboard.delete(second)
        #expect(hasGroups == [true, false])
    }

    @Test("after copying a whole group, the shortcut goes on giving the current group's items", arguments: [false, true])
    func shortcutAfterCopyingWholeGroup(isTrusted: Bool) async throws {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let recorder = Recorder()
        recorder.isTrusted = isTrusted
        let (clipboard, paster, _) = make(pasteboard, recorder)
        for text in ["d", "c", "b", "a"] { clipboard.record(text) }
        func id(_ text: String) -> ClipboardEntry.ID { clipboard.history.entries.first { $0.text == text }!.id }
        let first = id("a"), second = id("c")
        clipboard.combine(id("b"), onto: first)
        clipboard.combine(id("d"), onto: second)

        let whole = try #require(clipboard.history.groups.first { $0.id == first })
        #expect(clipboard.copyGroup(whole, asColumn: false))
        #expect(pasteboard.string(forType: .string) == "a\tb")

        var given: [String?] = []
        for _ in 0..<2 {
            let restore = paster.pasteGroup()
            given.append(pasteboard.string(forType: .string))
            await restore?.value
        }
        #expect(given == ["c", "d"])
    }
}
