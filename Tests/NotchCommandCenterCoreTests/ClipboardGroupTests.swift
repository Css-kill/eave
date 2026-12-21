import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("Clipboard groups")
struct ClipboardGroupTests {
    private func history(_ texts: [String], limit: Int = 100) -> ClipboardHistory {
        var history = ClipboardHistory(limit: limit)
        for text in texts.reversed() { history.record(text) }
        return history
    }

    private func id(_ text: String, in history: ClipboardHistory) -> ClipboardEntry.ID {
        history.entries.first { $0.text == text }!.id
    }

    private func items(_ id: ClipboardEntry.ID, in history: ClipboardHistory) -> [String] {
        history.entries.first { $0.id == id }?.content.groupItems.map(\.displayText) ?? []
    }

    @Test("dropping one entry on another puts both in a pinned group, the current one")
    func combine() {
        var history = history(["男", "38", "运营", "other"])
        let target = id("男", in: history)
        history.combine(id("38", in: history), onto: target)
        history.combine(id("运营", in: history), onto: target)

        #expect(items(target, in: history) == ["男", "38", "运营"])
        #expect(history.entries.count == 2)
        let group = history.currentGroup
        #expect(group?.id == target)
        #expect(group?.isGroup == true)
        #expect(group?.isPinned == true)

        history.combine(target, onto: target)
        #expect(items(target, in: history).count == 3)
    }

    @Test("groups are never merged into anything")
    func groupsStayApart() {
        var history = history(["a", "b", "c", "d", "e"])
        let first = id("a", in: history), second = id("c", in: history)
        history.combine(id("b", in: history), onto: first)
        history.combine(id("d", in: history), onto: second)
        let before = history

        history.combine(first, onto: second)
        history.combine(first, onto: id("e", in: history))
        #expect(history == before)
    }

    @Test("an item moves to another group by itself")
    func moveItemBetweenGroups() {
        var history = history(["a", "b", "c", "d", "e"])
        let first = id("a", in: history), second = id("d", in: history)
        for text in ["b", "c"] { history.combine(id(text, in: history), onto: first) }
        history.combine(id("e", in: history), onto: second)
        history.useGroup(first)

        history.moveGroupItem(at: 1, from: first, onto: second)
        #expect(items(first, in: history) == ["a", "c"])
        #expect(items(second, in: history) == ["d", "e", "b"])
        #expect(history.currentGroup?.id == first)

        history.moveGroupItem(at: 0, from: first, onto: first)
        history.moveGroupItem(at: 9, from: first, onto: second)
        #expect(items(first, in: history) == ["a", "c"])

        // Emptied, a group goes away.
        history.moveGroupItem(at: 0, from: first, onto: second)
        #expect(items(first, in: history) == ["c"])
        history.moveGroupItem(at: 0, from: first, onto: second)
        #expect(history.entries.map(\.id) == [second])
        #expect(items(second, in: history) == ["d", "e", "b", "a", "c"])
    }

    @Test("an item dropped on a plain entry starts a new group with it")
    func moveItemOntoEntry() {
        var history = history(["a", "b", "c", "d"])
        let group = id("a", in: history), target = id("d", in: history)
        for text in ["b", "c"] { history.combine(id(text, in: history), onto: group) }
        history.moveGroupItem(at: 2, from: group, onto: target)
        #expect(items(group, in: history) == ["a", "b"])
        #expect(items(target, in: history) == ["d", "c"])
        #expect(history.currentGroup?.id == target)
    }

    @Test("items can be reordered, taken out and split up again")
    func editing() {
        var history = history(["a", "b", "c", "d"])
        let group = id("a", in: history)
        for text in ["b", "c"] { history.combine(id(text, in: history), onto: group) }

        history.moveGroupItem(in: group, from: 2, to: 0)
        #expect(items(group, in: history) == ["c", "a", "b"])
        history.moveGroupItem(in: group, from: 5, to: 0)
        #expect(items(group, in: history) == ["c", "a", "b"])

        history.removeGroupItem(at: 1, from: group)
        #expect(items(group, in: history) == ["c", "b"])
        #expect(history.entries.first?.text == "a")

        history.ungroup(group)
        #expect(history.entries.map(\.text) == ["c", "b", "a", "d"])
        #expect(history.entries.allSatisfy { !$0.isPinned && !$0.isGroup })
        #expect(Set(history.entries.map(\.id)).count == 4)
    }

    @Test("a group stays, with its name, until its last item is taken out")
    func lastItem() {
        var history = history(["a", "b"])
        let group = id("a", in: history)
        history.combine(id("b", in: history), onto: group)
        history.renameGroup(group, to: "name")
        history.removeGroupItem(at: 0, from: group)
        #expect(items(group, in: history) == ["b"])
        #expect(history.currentGroup?.groupName == "name")

        history.removeGroupItem(at: 0, from: group)
        #expect(history.entries.map(\.text) == ["b", "a"])
        #expect(history.entries.allSatisfy { !$0.isGroup })
    }

    @Test("a group outlives clearing and newer copies, and is saved")
    func lasts() throws {
        var history = history(["a", "b", "c"], limit: 3)
        let group = id("a", in: history)
        history.combine(id("b", in: history), onto: group)
        for index in 0..<5 { history.record("new \(index)") }
        history.clearUnpinned()
        #expect(items(group, in: history) == ["a", "b"])

        let decoded = try JSONDecoder().decode(ClipboardHistory.self, from: JSONEncoder().encode(history))
        #expect(decoded == history)
        #expect(history.entries(matching: "b").map(\.id) == [group])
    }

    @Test("a group copies as spreadsheet cells, quoting what would break them")
    func tableText() {
        let plain = ClipboardContent.group([.text("男"), .text("38"), .text("运营")])
        #expect(plain.tableText(separator: "\t") == "男\t38\t运营")
        #expect(plain.tableText(separator: "\n") == "男\n38\n运营")
        let odd = ClipboardContent.group([.text("line 1\nline 2"), .text("a\tb"), .text("say \"hi\"")])
        #expect(odd.tableText(separator: "\t") == "\"line 1\nline 2\"\t\"a\tb\"\tsay \"hi\"")
        let mixed = ClipboardContent.group([.text("a"), .files([URL(fileURLWithPath: "/x")])])
        #expect(mixed.tableText(separator: "\t") == nil)
        #expect(ClipboardContent.text("a").tableText(separator: "\t") == nil)
    }

    @Test("a group can be named, found by its name, and keeps it")
    func naming() throws {
        var history = history(["男", "38", "运营", "other"])
        let group = id("男", in: history)
        history.renameGroup(group, to: "too early")
        #expect(history.entries.first { $0.id == group }?.groupName == nil)

        history.combine(id("38", in: history), onto: group)
        history.renameGroup(group, to: "  张三\n")
        #expect(history.currentGroup?.groupName == "张三")
        #expect(history.entries(matching: "张三").map(\.id) == [group])
        #expect(history.entries(matching: "38").map(\.id) == [group])

        let decoded = try JSONDecoder().decode(ClipboardHistory.self, from: JSONEncoder().encode(history))
        #expect(decoded == history)

        history.renameGroup(group, to: " ")
        #expect(history.currentGroup?.groupName == nil)
    }

    @Test("the numbers are for pinned entries only, not groups")
    func groupsTakeNoNumber() throws {
        var history = history(["a", "b", "c", "d"])
        history.togglePin(id("a", in: history))
        history.togglePin(id("c", in: history))
        let group = id("a", in: history)
        history.combine(id("b", in: history), onto: group)
        #expect(history.entry(inPinSlot: 1) == nil)
        #expect(history.entry(inPinSlot: 2)?.text == "c")

        // Groups stay pinned, and come after the pinned entries.
        history.togglePin(group)
        #expect(history.currentGroup?.isPinned == true)
        let page = ClipboardHistoryPage(entries: history.entries, index: 0, perPage: 10)
        #expect(page.pinnedEntries.map(\.id) == [id("c", in: history), group])

        // A group saved with a number gives it up.
        let data = try JSONEncoder().encode(history)
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        var entries = try #require(object["entries"] as? [[String: Any]])
        let index = try #require(entries.firstIndex { $0["id"] as? String == group.uuidString })
        entries[index]["pinSlot"] = 1
        var old = object
        old["entries"] = entries
        var loaded = try JSONDecoder().decode(ClipboardHistory.self, from: JSONSerialization.data(withJSONObject: old))
        loaded.fillPinSlots()
        #expect(loaded.entry(inPinSlot: 1) == nil)
        #expect(loaded.currentGroup?.id == group)
    }

    @Test("the user picks the current group; without a pick it is the first")
    func currentGroup() throws {
        var history = history(["a", "b", "c", "d"])
        #expect(history.currentGroup == nil)
        let first = id("a", in: history), second = id("c", in: history)
        history.combine(id("b", in: history), onto: first)
        history.combine(id("d", in: history), onto: second)
        #expect(history.currentGroup?.id == second)

        history.useGroup(first)
        let decoded = try JSONDecoder().decode(ClipboardHistory.self, from: JSONEncoder().encode(history))
        #expect(decoded.currentGroup?.id == first)

        history.delete(first)
        #expect(history.currentGroup?.id == second)
        history.ungroup(second)
        #expect(history.currentGroup == nil)
    }

    @Test("groups are listed in the order they were made, whatever happens to them later")
    func orderMade() throws {
        // "e" was copied last of all, so going by copies would turn these round.
        var history = history(["e", "f", "c", "d", "a", "b", "x"])
        let first = id("a", in: history), second = id("c", in: history), third = id("e", in: history)
        history.combine(id("b", in: history), onto: first)
        history.combine(id("d", in: history), onto: second)
        history.combine(id("f", in: history), onto: third)
        #expect(history.groups.map(\.id) == [first, second, third])

        history.useGroup(third)
        history.combine(id("x", in: history), onto: second)
        history.record("new")
        #expect(history.groups.map(\.id) == [first, second, third])
        let page = ClipboardHistoryPage(entries: history.entries, index: 0, perPage: 10)
        #expect(page.pinnedEntries.map(\.id) == [first, second, third])

        var decoded = try JSONDecoder().decode(ClipboardHistory.self, from: JSONEncoder().encode(history))
        #expect(decoded.groups.map(\.id) == [first, second, third])

        // A later group goes last even after an earlier one is gone.
        decoded.delete(first)
        decoded.record("g")
        decoded.record("h")
        decoded.combine(id("g", in: decoded), onto: id("h", in: decoded))
        #expect(decoded.groups.prefix(2).map(\.id) == [second, third])
        #expect(decoded.groups.last?.content.displayText == "h · g")
    }
}
