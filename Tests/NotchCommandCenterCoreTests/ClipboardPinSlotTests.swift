import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("Clipboard pin slots")
struct ClipboardPinSlotTests {
    private func history(_ texts: [String]) -> ClipboardHistory {
        var history = ClipboardHistory(limit: 100)
        for text in texts.reversed() { history.record(text) }
        return history
    }

    private func id(_ text: String, in history: ClipboardHistory) -> ClipboardEntry.ID {
        history.entries.first { $0.text == text }!.id
    }

    @Test("pinning takes the lowest free number and unpinning gives it back")
    func lowestFreeSlot() {
        var history = history(["a", "b", "c"])
        for text in ["a", "b"] { history.togglePin(id(text, in: history)) }
        #expect(history.entry(inPinSlot: 1)?.text == "a")
        #expect(history.entry(inPinSlot: 2)?.text == "b")

        history.togglePin(id("a", in: history))
        #expect(history.entry(inPinSlot: 1) == nil)
        history.togglePin(id("c", in: history))
        #expect(history.entry(inPinSlot: 1)?.text == "c")
        #expect(history.entry(inPinSlot: 2)?.text == "b")
    }

    @Test("a number stays with its entry when the entry is used or copied again")
    func slotSurvivesReuse() {
        var history = history(["a", "b"])
        history.togglePin(id("a", in: history))
        history.togglePin(id("b", in: history))

        history.moveToFront(id("b", in: history))
        history.record("b")

        #expect(history.entry(inPinSlot: 1)?.text == "a")
        #expect(history.entry(inPinSlot: 2)?.text == "b")
        let page = ClipboardHistoryPage(entries: history.entries, index: 0, perPage: 10)
        #expect(page.pinnedEntries.map(\.text) == ["a", "b"])
    }

    @Test("a tenth pinned entry waits for a number to come free")
    func onlyNineSlots() {
        let texts = (1...10).map { "item \($0)" }
        var history = history(texts)
        for text in texts { history.togglePin(id(text, in: history)) }
        #expect(history.entries.compactMap(\.pinSlot).sorted() == Array(1...9))
        #expect(history.entries.first { $0.text == "item 10" }?.isPinned == true)

        history.delete(id("item 4", in: history))
        #expect(history.entry(inPinSlot: 4)?.text == "item 10")
    }

    @Test("numbers are saved, and entries pinned before there were any get one")
    func savedAndMigrated() throws {
        var saved = history(["a", "b"])
        saved.togglePin(id("b", in: saved))
        let decoded = try JSONDecoder().decode(ClipboardHistory.self, from: JSONEncoder().encode(saved))
        #expect(decoded.entry(inPinSlot: 1)?.text == "b")

        let old = ClipboardHistory(entries: [
            ClipboardEntry(text: "x", isPinned: true), ClipboardEntry(text: "y"), ClipboardEntry(text: "z", isPinned: true)
        ])
        #expect(old.entries.map(\.pinSlot) == [1, nil, 2])
    }
}
