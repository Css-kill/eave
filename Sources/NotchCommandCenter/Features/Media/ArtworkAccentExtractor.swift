import CoreGraphics
import Foundation
import ImageIO
import NotchCommandCenterCore

enum ArtworkAccentExtractor {
    /// Downsamples artwork to a tiny thumbnail and derives a vivid accent
    /// color from it. Cheap enough to run per track change off the main thread.
    static func accent(from artworkData: Data) -> AccentColor? {
        guard
            let source = CGImageSourceCreateWithData(artworkData as CFData, nil),
            let thumbnail = CGImageSourceCreateThumbnailAtIndex(
                source,
                0,
                [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: 20
                ] as CFDictionary
            )
        else {
            return nil
        }

        let width = thumbnail.width
        let height = thumbnail.height
        guard width > 0, height > 0 else { return nil }

        var buffer = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = buffer.withUnsafeMutableBytes { raw -> Bool in
            guard
                let context = CGContext(
                    data: raw.baseAddress,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: width * 4,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                )
            else {
                return false
            }
            context.draw(thumbnail, in: CGRect(x: 0, y: 0, width: CGFloat(width), height: CGFloat(height)))
            return true
        }
        guard drawn else { return nil }

        var pixels: [(red: Double, green: Double, blue: Double)] = []
        pixels.reserveCapacity(width * height)
        for index in stride(from: 0, to: buffer.count, by: 4) {
            guard buffer[index + 3] > 16 else { continue }
            pixels.append(
                (
                    red: Double(buffer[index]) / 255,
                    green: Double(buffer[index + 1]) / 255,
                    blue: Double(buffer[index + 2]) / 255
                )
            )
        }

        return AccentColor.fromPixels(pixels)
    }
}
