import AppKit
import SwiftUI

struct AsyncDataImage<Content: View, Placeholder: View>: View {
    let data: Data?
    let maxPixelSize: CGFloat
    @ViewBuilder var content: (NSImage) -> Content
    @ViewBuilder var placeholder: () -> Placeholder

    @State private var renderedImage: RenderedImage?

    var body: some View {
        Group {
            if let renderedImage, renderedImage.key == imageKey {
                content(renderedImage.image)
            } else {
                placeholder()
            }
        }
        .task(id: imageKey) {
            await loadImage(for: imageKey)
        }
    }

    private var imageKey: String {
        guard let data else { return "nil-\(Int(maxPixelSize))" }
        return "\(data.count)-\(data.hashValue)-\(Int(maxPixelSize.rounded(.up)))"
    }

    @MainActor
    private func loadImage(for key: String) async {
        guard let data else {
            renderedImage = nil
            return
        }

        let pixelSize = maxPixelSize
        let box = await Task.detached(priority: .utility) {
            NotchImageRenderer.downsampledImage(data: data, maxPixelSize: pixelSize).map(RenderedImageBox.init)
        }.value

        guard imageKey == key else { return }
        renderedImage = box.map { RenderedImage(key: key, image: $0.image) }
    }
}

private struct RenderedImage {
    var key: String
    var image: NSImage
}

private final class RenderedImageBox: @unchecked Sendable {
    let image: NSImage

    init(image: NSImage) {
        self.image = image
    }
}
