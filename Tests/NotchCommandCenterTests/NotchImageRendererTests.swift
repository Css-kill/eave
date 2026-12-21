import AppKit
import Testing
@testable import NotchCommandCenter

@Suite("Notch image renderer")
struct NotchImageRendererTests {
    @Test("downsampled image respects the requested maximum pixel size")
    func downsampledImageRespectsRequestedMaximumPixelSize() throws {
        let data = try pngData(width: 200, height: 120)

        let image = try #require(NotchImageRenderer.downsampledImage(data: data, maxPixelSize: 50))
        let cgImage = try #require(image.cgImage(forProposedRect: nil, context: nil, hints: nil))

        #expect(max(cgImage.width, cgImage.height) <= 50)
    }

    private func pngData(width: Int, height: Int) throws -> Data {
        let image = NSImage(size: NSSize(width: width, height: height))
        image.lockFocus()
        NSColor.systemMint.setFill()
        NSRect(x: 0, y: 0, width: width, height: height).fill()
        image.unlockFocus()

        let tiff = try #require(image.tiffRepresentation)
        let rep = try #require(NSBitmapImageRep(data: tiff))
        return try #require(rep.representation(using: .png, properties: [:]))
    }
}
