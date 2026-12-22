import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("Clipboard history")
struct ClipboardHistoryTests {
    @Test("adds recent text to the front and removes duplicates")
    func addsRecentTextToFrontAndRemovesDuplicates() {
        var history = ClipboardHistory(limit: 3)

        history.record("alpha")
        history.record("beta")
        history.record("alpha")

        #expect(history.entries.map(\.text) == ["alpha", "beta"])
        #expect(history.entries.first?.isPinned == false)
    }

    @Test("trims empty text and caps unpinned entries")
    func trimsEmptyTextAndCapsUnpinnedEntries() {
        var history = ClipboardHistory(limit: 2)

        history.record("  ")
        history.record("one")
        history.record("two")
        history.record("three")

        #expect(history.entries.map(\.text) == ["three", "two"])
    }

    @Test("keeps pinned entries when capping history")
    func keepsPinnedEntriesWhenCappingHistory() throws {
        var history = ClipboardHistory(limit: 2)

        history.record("one")
        history.record("two")
        let firstID = try #require(history.entries.last?.id)
        history.togglePin(firstID)
        history.record("three")
        history.record("four")

        #expect(history.entries.map(\.text) == ["four", "three", "one"])
        #expect(history.entries.last?.isPinned == true)
    }

    @Test("a reused entry moves to the front as the same entry")
    func reusedEntryKeepsItsIdentity() throws {
        var history = ClipboardHistory()
        history.record("a", now: Date(timeIntervalSince1970: 1))
        history.record("b", now: Date(timeIntervalSince1970: 2))
        let old = try #require(history.entries.last)
        history.togglePin(old.id)

        history.moveToFront(old.id, now: Date(timeIntervalSince1970: 3))

        #expect(history.entries.map(\.text) == ["a", "b"])
        #expect(history.entries[0].id == old.id)
        #expect(history.entries[0].isPinned)
        #expect(history.entries[0].createdAt == Date(timeIntervalSince1970: 3))
    }

    @Test("copied files are kept as files, once per selection")
    func recordsFiles() throws {
        let report = URL(fileURLWithPath: "/Users/me/Report.pdf")
        let app = URL(fileURLWithPath: "/Users/me/Eave.dmg")
        var history = ClipboardHistory()
        history.recordFiles([report])
        history.recordFiles([report, app])
        history.recordFiles([report])
        history.recordFiles([])

        #expect(history.entries.map(\.fileURLs) == [[report], [report, app]])
        #expect(history.entries[0].content.presentationKind == .file)
        #expect(history.entries[1].text == "Report.pdf, Eave.dmg")
        #expect(history.entries(matching: "eave").count == 1)

        let decoded = try JSONDecoder().decode(ClipboardHistory.self, from: JSONEncoder().encode(history))
        #expect(decoded.entries.map(\.fileURLs) == history.entries.map(\.fileURLs))
    }

    @Test("images have their own cap, so they do not push text out")
    func imagesAreCappedSeparately() throws {
        var history = ClipboardHistory(limit: 4)
        history.imageLimit = 1
        history.record("old")
        for byte in 1...3 {
            history.recordImage(ClipboardImageContent(pngData: Data([UInt8(byte)]), pixelWidth: 1, pixelHeight: 1))
        }
        history.record("new")

        #expect(history.entries.map(\.plainText) == ["new", nil, "old"])
        #expect(history.entries[1].imageContent?.pngData == Data([3]))
        // The cap is the app's choice, not part of the saved file.
        let json = try #require(String(data: JSONEncoder().encode(history), encoding: .utf8))
        #expect(!json.contains("imageLimit"))
        #expect(try JSONDecoder().decode(ClipboardHistory.self, from: Data(json.utf8)).entries.count == 3)
    }

    @Test("a filtered list is paged with pinned entries first")
    func pagesAnyEntries() {
        var history = ClipboardHistory(limit: 200)
        for index in 0..<120 { history.record("item \(index)") }
        history.togglePin(history.entries[119].id)

        let first = ClipboardHistoryPage(entries: history.entries, index: 0, perPage: 50)
        let last = ClipboardHistoryPage(entries: history.entries, index: 9, perPage: 50)

        #expect(first.pinnedEntries.map(\.text) == ["item 0"])
        #expect(first.recentEntries.count == 49)
        #expect(first.pageCount == 3)
        #expect(last.pageIndex == 2)
        #expect(last.visibleEntriesCount == 20)
        #expect(!last.hasNext)
        #expect(ClipboardHistoryPage(entries: [], index: 3, perPage: 50).pageCount == 1)
    }

    @Test("folded groups leave their room on the page to recent entries")
    func foldedGroupsMakeRoom() {
        var history = ClipboardHistory(limit: 100)
        history.record("pinned")
        history.togglePin(history.entries[0].id)
        for index in 0..<6 {
            history.record("a\(index)")
            history.record("b\(index)")
            history.combine(history.entries[0].id, onto: history.entries[1].id)
        }
        for index in 0..<12 { history.record("item \(index)") }

        let open = ClipboardHistoryPage(entries: history.entries, index: 0, perPage: 10)
        let folded = ClipboardHistoryPage(entries: history.entries, index: 0, perPage: 10, foldsGroups: true)

        #expect(open.groupCount == 6)
        #expect(open.recentEntries.count == 3)
        #expect(folded.groupCount == 6)
        #expect(folded.pinnedEntries.map(\.text) == ["pinned"])
        #expect(folded.recentEntries.count == 9)
        #expect(folded.pageCount == 2)
    }

    @Test("a history of nothing but folded groups still counts them")
    func onlyFoldedGroups() {
        var history = ClipboardHistory(limit: 10)
        history.record("a")
        history.record("b")
        history.combine(history.entries[0].id, onto: history.entries[1].id)

        let page = ClipboardHistoryPage(entries: history.entries, index: 0, perPage: 10, foldsGroups: true)

        #expect(page.visibleEntriesCount == 0)
        #expect(page.groupCount == 1)
        #expect(!page.isEmpty)
        #expect(ClipboardHistoryPage(entries: [], index: 0, perPage: 10, foldsGroups: true).isEmpty)
    }

    @Test("clears all clipboard entries")
    func clearsAllClipboardEntries() {
        var history = ClipboardHistory(limit: 3)

        history.record("one")
        history.record("two")
        history.clear()

        #expect(history.entries.isEmpty)
    }

    @Test("records image entries and removes duplicate images")
    func recordsImageEntriesAndRemovesDuplicateImages() throws {
        var history = ClipboardHistory(limit: 3)
        let firstImage = ClipboardImageContent(
            pngData: Data([0x89, 0x50, 0x4E, 0x47, 0x01]),
            pixelWidth: 120,
            pixelHeight: 80
        )

        history.recordImage(firstImage, now: Date(timeIntervalSinceReferenceDate: 1))
        history.record("note", now: Date(timeIntervalSinceReferenceDate: 2))
        history.recordImage(firstImage, now: Date(timeIntervalSinceReferenceDate: 3))

        #expect(history.entries.count == 2)
        #expect(history.entries.first?.content == .image(firstImage))
        #expect(history.entries.first?.text == "Image 120 x 80")
        #expect(history.entries.map(\.text) == ["Image 120 x 80", "note"])
    }

    @Test("caps unpinned image entries but keeps pinned images")
    func capsUnpinnedImageEntriesButKeepsPinnedImages() throws {
        var history = ClipboardHistory(limit: 1)
        let pinnedImage = ClipboardImageContent(pngData: Data([1]), pixelWidth: 10, pixelHeight: 10)
        let newerImage = ClipboardImageContent(pngData: Data([2]), pixelWidth: 20, pixelHeight: 20)

        history.recordImage(pinnedImage)
        let pinnedID = try #require(history.entries.first?.id)
        history.togglePin(pinnedID)
        history.recordImage(newerImage)

        #expect(history.entries.map(\.content) == [.image(newerImage), .image(pinnedImage)])
        #expect(history.entries.last?.isPinned == true)
    }

    @Test("decodes legacy text-only entries")
    func decodesLegacyTextOnlyEntries() throws {
        let legacyJSON = """
        {
          "entries": [
            {
              "id": "00000000-0000-0000-0000-000000000001",
              "text": "legacy text",
              "createdAt": 0,
              "isPinned": true
            }
          ],
          "limit": 20
        }
        """.data(using: .utf8)!

        let history = try JSONDecoder().decode(ClipboardHistory.self, from: legacyJSON)

        #expect(history.entries.first?.content == .text("legacy text"))
        #expect(history.entries.first?.text == "legacy text")
        #expect(history.entries.first?.isPinned == true)
    }

    @Test("classifies clipboard content for row presentation")
    func classifiesClipboardContentForRowPresentation() {
        let image = ClipboardImageContent(pngData: Data([1]), pixelWidth: 24, pixelHeight: 24)

        #expect(ClipboardContent.text("https://developer.apple.com/documentation/swiftui").presentationKind == .link)
        #expect(ClipboardContent.text("swift build --configuration release").presentationKind == .command)
        #expect(ClipboardContent.text("#57dbbd").presentationKind == .color(hex: "#57DBBD"))
        #expect(ClipboardContent.text("会议室已改到 3F-北侧，14:00 开始").presentationKind == .plainText)
        #expect(ClipboardContent.image(image).presentationKind == .image)
    }

    @Test("display pages keep pinned first and cap visible rows at five")
    func displayPagesKeepPinnedFirstAndCapVisibleRowsAtFive() throws {
        var history = ClipboardHistory(limit: 10)
        for index in 1...8 {
            history.record("item \(index)", now: Date(timeIntervalSinceReferenceDate: TimeInterval(index)))
        }

        let pinnedIDs = try [
            #require(history.entries.first { $0.text == "item 3" }?.id),
            #require(history.entries.first { $0.text == "item 6" }?.id)
        ]
        pinnedIDs.forEach { history.togglePin($0) }

        let firstPage = history.displayPage(index: 0, perPage: 5)
        let secondPage = history.displayPage(index: 1, perPage: 5)
        let clampedPage = history.displayPage(index: 10, perPage: 5)

        #expect(firstPage.pageIndex == 0)
        #expect(firstPage.pageCount == 2)
        #expect(firstPage.visibleEntriesCount == 5)
        #expect(firstPage.pinnedEntries.map(\.text) == ["item 3", "item 6"])
        #expect(firstPage.recentEntries.map(\.text) == ["item 8", "item 7", "item 5"])
        #expect(firstPage.hasPrevious == false)
        #expect(firstPage.hasNext)

        #expect(secondPage.pageIndex == 1)
        #expect(secondPage.visibleEntriesCount == 3)
        #expect(secondPage.pinnedEntries.isEmpty)
        #expect(secondPage.recentEntries.map(\.text) == ["item 4", "item 2", "item 1"])
        #expect(secondPage.hasPrevious)
        #expect(secondPage.hasNext == false)
        #expect(clampedPage.pageIndex == 1)
    }

    @Test("privacy filter skips likely sensitive text")
    func privacyFilterSkipsLikelySensitiveText() {
        #expect(ClipboardPrivacyFilter.shouldRecord("normal note"))
        #expect(ClipboardPrivacyFilter.shouldRecord("password=hunter2") == false)
        #expect(ClipboardPrivacyFilter.shouldRecord("sk-proj-example-secret") == false)
        #expect(ClipboardPrivacyFilter.shouldRecord("4111 1111 1111 1111") == false)
        #expect(ClipboardPrivacyFilter.shouldRecord("password=hunter2", protectSensitiveContent: false))
    }
}
