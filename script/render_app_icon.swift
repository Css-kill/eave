import AppKit
import CoreGraphics

// Renders the Eave app icon: a notch hanging from the top edge like an eave,
// with warm dusk light spilling out beneath it.
//
//   swift script/render_app_icon.swift <out.png> [--small]
//
// --small leaves out the live activity inside the notch; it is used for the
// 16 and 32 pt sizes, where that detail turns to noise.
// Canvas 1024 on Apple's macOS grid: an 824 squircle with margin and shadow.
let size: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "eave.png"
let small = CommandLine.arguments.contains("--small")
let cs = CGColorSpace(name: CGColorSpace.displayP3)!
let ctx = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
// Work top-left origin.
ctx.translateBy(x: 0, y: size)
ctx.scaleBy(x: 1, y: -1)

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: cs, components: [CGFloat((hex >> 16) & 0xff) / 255, CGFloat((hex >> 8) & 0xff) / 255, CGFloat(hex & 0xff) / 255, a])!
}

func squircle(_ r: CGRect, n: CGFloat = 4.4) -> CGPath {
    let p = CGMutablePath()
    let a = r.width / 2, b = r.height / 2, cx = r.midX, cy = r.midY
    let steps = 720
    for i in 0...steps {
        let t = CGFloat(i) / CGFloat(steps) * 2 * .pi
        let c = cos(t), s = sin(t)
        let x = cx + a * (c >= 0 ? 1 : -1) * pow(abs(c), 2 / n)
        let y = cy + b * (s >= 0 ? 1 : -1) * pow(abs(s), 2 / n)
        i == 0 ? p.move(to: CGPoint(x: x, y: y)) : p.addLine(to: CGPoint(x: x, y: y))
    }
    p.closeSubpath()
    return p
}

let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = squircle(tile)

// Drop shadow under the tile.
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: 14), blur: 34, color: rgb(0x000000, 0.42))
ctx.addPath(tilePath)
ctx.setFillColor(rgb(0x120E22))
ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(tilePath)
ctx.clip()

// Dusk sky: violet at the top fading to ink at the foot.
let sky = CGGradient(colorsSpace: cs, colors: [rgb(0x2E2157), rgb(0x1A1433), rgb(0x0C0A17)] as CFArray, locations: [0, 0.55, 1])!
ctx.drawLinearGradient(sky, start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 924), options: [])

// Notch geometry.
let notchTop: CGFloat = 60
let notchBottom: CGFloat = 292
let x0: CGFloat = 262, x1: CGFloat = 762
let r: CGFloat = 96, ear: CGFloat = 44
let edgeY: CGFloat = 100

// The glow that spills from under the eave.
let glowCenter = CGPoint(x: 512, y: notchBottom + 20)
let glow = CGGradient(colorsSpace: cs, colors: [
    rgb(0xFFD08A, 1.0), rgb(0xFF9A6B, 0.92), rgb(0xFF5F7E, 0.70), rgb(0x8A4BC4, 0.34), rgb(0x2E2157, 0)
] as CFArray, locations: [0, 0.16, 0.36, 0.62, 1])!
ctx.saveGState()
// Wider than tall: light pooling under a roofline.
ctx.translateBy(x: glowCenter.x, y: glowCenter.y)
ctx.scaleBy(x: 1.3, y: 1.12)
ctx.drawRadialGradient(glow, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 600, options: [])
ctx.restoreGState()

// The light landing on the "sill" at the foot of the tile.
let sill = CGGradient(colorsSpace: cs, colors: [rgb(0xFF9A6B, 0.30), rgb(0xFF5F7E, 0.12), rgb(0xFF5F7E, 0)] as CFArray, locations: [0, 0.45, 1])!
ctx.saveGState()
ctx.translateBy(x: 512, y: 905)
ctx.scaleBy(x: 2.2, y: 0.55)
ctx.drawRadialGradient(sill, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 260, options: [])
ctx.restoreGState()

// Notch: hangs from the top edge, ears flaring into the edge like the real one.
let notch = CGMutablePath()
notch.move(to: CGPoint(x: x0 - ear, y: notchTop))
notch.addLine(to: CGPoint(x: x0 - ear, y: edgeY))
notch.addQuadCurve(to: CGPoint(x: x0, y: edgeY + ear), control: CGPoint(x: x0, y: edgeY))
notch.addLine(to: CGPoint(x: x0, y: notchBottom - r))
notch.addArc(tangent1End: CGPoint(x: x0, y: notchBottom), tangent2End: CGPoint(x: x0 + r, y: notchBottom), radius: r)
notch.addLine(to: CGPoint(x: x1 - r, y: notchBottom))
notch.addArc(tangent1End: CGPoint(x: x1, y: notchBottom), tangent2End: CGPoint(x: x1, y: notchBottom - r), radius: r)
notch.addLine(to: CGPoint(x: x1, y: edgeY + ear))
notch.addQuadCurve(to: CGPoint(x: x1 + ear, y: edgeY), control: CGPoint(x: x1, y: edgeY))
notch.addLine(to: CGPoint(x: x1 + ear, y: notchTop))
notch.closeSubpath()

// Soft cast shadow of the notch onto the glow.
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: 10), blur: 28, color: rgb(0x1A0820, 0.55))
ctx.addPath(notch)
ctx.setFillColor(rgb(0x000000))
ctx.fillPath()
ctx.restoreGState()

// Rim light along the lower edge of the notch.
ctx.saveGState()
ctx.addPath(notch)
ctx.clip()
let rim = CGGradient(colorsSpace: cs, colors: [rgb(0xFFFFFF, 0), rgb(0xFFE2C4, 0.22)] as CFArray, locations: [0, 1])!
ctx.addPath(notch)
ctx.setLineWidth(6)
ctx.replacePathWithStrokedPath()
ctx.clip()
ctx.drawLinearGradient(rim, start: CGPoint(x: 0, y: edgeY + 60), end: CGPoint(x: 0, y: notchBottom), options: [])
ctx.restoreGState()

// Live activity inside the notch: a small cover and level bars.
if !small {
let rowMid: CGFloat = (edgeY + 36 + notchBottom) / 2 + 6
let art = CGRect(x: x0 + 52, y: rowMid - 40, width: 80, height: 80)
ctx.saveGState()
ctx.addPath(CGPath(roundedRect: art, cornerWidth: 22, cornerHeight: 22, transform: nil))
ctx.clip()
let artGrad = CGGradient(colorsSpace: cs, colors: [rgb(0xFFC37A), rgb(0xFF5F7E), rgb(0x7B4BD0)] as CFArray, locations: [0, 0.55, 1])!
ctx.drawLinearGradient(artGrad, start: CGPoint(x: art.minX, y: art.minY), end: CGPoint(x: art.maxX, y: art.maxY), options: [])
ctx.restoreGState()

let heights: [CGFloat] = [30, 58, 84, 48, 70, 36]
let barW: CGFloat = 13, gap: CGFloat = 11
var bx = x1 - 52 - (CGFloat(heights.count) * barW + CGFloat(heights.count - 1) * gap)
let barGrad = CGGradient(colorsSpace: cs, colors: [rgb(0xFFD08A), rgb(0xFF6F7D)] as CFArray, locations: [0, 1])!
for h in heights {
    let bar = CGRect(x: bx, y: rowMid - h / 2, width: barW, height: h)
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: bar, cornerWidth: barW / 2, cornerHeight: barW / 2, transform: nil))
    ctx.clip()
    ctx.drawLinearGradient(barGrad, start: CGPoint(x: 0, y: rowMid - 42), end: CGPoint(x: 0, y: rowMid + 42), options: [])
    ctx.restoreGState()
    bx += barW + gap
}
}

ctx.restoreGState()

// Hairline on the tile edge, brighter at the top, for definition on dark docks.
ctx.saveGState()
ctx.addPath(tilePath)
ctx.setLineWidth(3)
ctx.replacePathWithStrokedPath()
ctx.clip()
let edge = CGGradient(colorsSpace: cs, colors: [rgb(0xFFFFFF, 0.20), rgb(0xFFFFFF, 0.04)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(edge, start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 924), options: [])
ctx.restoreGState()

let image = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: image)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote", out)
