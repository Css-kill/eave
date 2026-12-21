import AppKit
import Testing
@testable import NotchCommandCenter
import NotchCommandCenterCore

@MainActor
@Suite("Clipboard files")
struct ClipboardFileTests {
    private let icon: Data = {
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 4, pixelsHigh: 4, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!
        return bitmap.tiffRepresentation!
    }()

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

    private func item(for url: URL, image: Data? = nil) -> NSPasteboardItem {
        let item = NSPasteboardItem()
        item.setString(url.absoluteString, forType: .fileURL)
        item.setString(url.lastPathComponent, forType: .string)
        if let image { item.setData(image, forType: .tiff) }
        return item
    }

    @Test("files copied in Finder are recorded as files, not as their icon or name")
    func recordsFilesNotIcons() {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let clipboard = makeFeature(pasteboard)
        let monitor = ClipboardMonitor(clipboard: clipboard, pasteboard: pasteboard)
        let urls = [URL(fileURLWithPath: "/Users/me/a.html"), URL(fileURLWithPath: "/Users/me/b.dmg")]

        pasteboard.clearContents()
        pasteboard.writeObjects(urls.map { item(for: $0, image: icon) })
        monitor.poll()

        #expect(clipboard.history.entries.map(\.fileURLs) == [urls])
    }

    @Test("an image an app passes along as a temporary file stays an image")
    func temporaryFileWithImageStaysAnImage() {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let clipboard = makeFeature(pasteboard)
        let monitor = ClipboardMonitor(clipboard: clipboard, pasteboard: pasteboard)

        pasteboard.clearContents()
        pasteboard.writeObjects([item(for: FileManager.default.temporaryDirectory.appendingPathComponent("shot.png"), image: icon)])
        monitor.poll()

        #expect(clipboard.history.entries.first?.imageContent != nil)
    }

    @Test("copying a file entry puts the files themselves on the pasteboard")
    func copiesFiles() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).txt")
        try Data("x".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let clipboard = makeFeature(pasteboard)
        clipboard.recordFiles([file])

        #expect(clipboard.copy(clipboard.history.entries[0]))

        let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
        #expect(urls?.map(\.lastPathComponent) == [file.lastPathComponent])
        #expect(pasteboard.string(forType: .string) == file.lastPathComponent)
    }

    @Test("a file that is gone is not copied and the pasteboard is left alone")
    func missingFileIsNotCopied() {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.setString("keep me", forType: .string)
        let clipboard = makeFeature(pasteboard)
        clipboard.recordFiles([URL(fileURLWithPath: "/nonexistent/gone.pdf")])

        #expect(!clipboard.copy(clipboard.history.entries[0]))
        #expect(pasteboard.string(forType: .string) == "keep me")
    }

    @Test("several days of copies are kept, not just the last 60")
    func keepsALongHistory() {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let clipboard = makeFeature(pasteboard)
        for index in 0..<520 { clipboard.record("item \(index)") }
        #expect(clipboard.history.entries.count == 500)
        #expect(clipboard.history.imageLimit == 60)
    }
}
