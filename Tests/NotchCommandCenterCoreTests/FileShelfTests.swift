import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("File shelf")
struct FileShelfTests {
    @Test("adds files to the front and removes duplicates")
    func addsFilesToFrontAndRemovesDuplicates() {
        var shelf = FileShelf(limit: 3)
        let first = URL(fileURLWithPath: "/tmp/one.txt")
        let second = URL(fileURLWithPath: "/tmp/two.txt")

        shelf.add(first, now: Date(timeIntervalSince1970: 1))
        shelf.add(second, now: Date(timeIntervalSince1970: 2))
        shelf.add(first, now: Date(timeIntervalSince1970: 3))

        #expect(shelf.items.map(\.url) == [first, second])
        #expect(shelf.items.first?.displayName == "one.txt")
    }

    @Test("caps unpinned files but preserves pinned files")
    func capsUnpinnedFilesButPreservesPinnedFiles() throws {
        var shelf = FileShelf(limit: 2)
        let one = URL(fileURLWithPath: "/tmp/one.txt")
        let two = URL(fileURLWithPath: "/tmp/two.txt")
        let three = URL(fileURLWithPath: "/tmp/three.txt")
        let four = URL(fileURLWithPath: "/tmp/four.txt")

        shelf.add(one)
        shelf.add(two)
        let pinnedID = try #require(shelf.items.last?.id)
        shelf.togglePin(pinnedID)
        shelf.add(three)
        shelf.add(four)

        #expect(shelf.items.map(\.url) == [four, three, one])
        #expect(shelf.items.last?.isPinned == true)
    }
}
