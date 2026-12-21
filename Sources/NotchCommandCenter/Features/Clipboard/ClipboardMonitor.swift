import AppKit
import NotchCommandCenterCore

@MainActor
final class ClipboardMonitor {
    private weak var clipboard: ClipboardFeature?
    private let pasteboard: NSPasteboard
    private var timer: Timer?
    private var lastChangeCount: Int

    init(clipboard: ClipboardFeature, pasteboard: NSPasteboard = .general) {
        self.clipboard = clipboard
        self.pasteboard = pasteboard
        self.lastChangeCount = pasteboard.changeCount
    }

    func start() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.poll() }
        }
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func poll() {
        guard let clipboard, clipboard.policy.monitoringEnabled else { return }
        guard pasteboard.changeCount != lastChangeCount else { return }
        lastChangeCount = pasteboard.changeCount
        // Copied from the history: already there.
        guard lastChangeCount != clipboard.ownChangeCount else { return }

        // Files first: Finder also offers their icon and name.
        let files = ClipboardPasteboardReader.fileURLs(from: pasteboard)
        if !files.isEmpty {
            clipboard.recordFiles(files)
        } else if let image = ClipboardPasteboardReader.imageContent(from: pasteboard) {
            clipboard.recordImage(image)
        } else if let text = pasteboard.string(forType: .string) {
            clipboard.record(text)
        }
    }
}

private enum ClipboardPasteboardReader {
    /// The copied files. None when an app passes an image along as a file of
    /// its own (a temporary or app data file): that is an image, and the file
    /// may soon be gone.
    static func fileURLs(from pasteboard: NSPasteboard) -> [URL] {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        let objects = pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [NSURL] ?? []
        // Finder may hand out ID-based URLs; keep the path.
        let urls = objects.compactMap { $0.filePathURL }
        let hasImage = pasteboard.availableType(from: [.png, .tiff]) != nil
        return hasImage && urls.allSatisfy(isAppOwned) ? [] : urls
    }

    private static func isAppOwned(_ url: URL) -> Bool {
        let path = url.path
        return ["/tmp/", "/private/tmp/", "/var/folders/", "/private/var/folders/", NSHomeDirectory() + "/Library/"]
            .contains { path.hasPrefix($0) }
    }

    static func imageContent(from pasteboard: NSPasteboard) -> ClipboardImageContent? {
        for type in [NSPasteboard.PasteboardType.png, .tiff] {
            guard let data = pasteboard.data(forType: type) else { continue }
            if let content = imageContent(fromImageData: data) {
                return content
            }
        }

        guard let image = NSImage(pasteboard: pasteboard) else { return nil }
        return imageContent(from: image)
    }

    private static func imageContent(fromImageData data: Data) -> ClipboardImageContent? {
        guard let image = NSImage(data: data) else { return nil }
        return imageContent(from: image)
    }

    private static func imageContent(from image: NSImage) -> ClipboardImageContent? {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }

        let representation = NSBitmapImageRep(cgImage: cgImage)
        guard let pngData = representation.representation(using: .png, properties: [:]) else {
            return nil
        }
        return ClipboardImageContent(
            pngData: pngData,
            pixelWidth: cgImage.width,
            pixelHeight: cgImage.height
        )
    }
}
