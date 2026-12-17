// Draws the app icon. Run from the root: swift scripts/icon.swift
import AppKit

let size = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
let s = CGFloat(size)

func color(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: space, components: [CGFloat((hex >> 16) & 255) / 255, CGFloat((hex >> 8) & 255) / 255, CGFloat(hex & 255) / 255, a])!
}

func radial(_ stops: [(UInt32, CGFloat, CGFloat)], _ from: CGPoint, _ to: CGPoint, _ radius: CGFloat, start: CGFloat = 0) {
    let g = CGGradient(colorsSpace: space, colors: stops.map { color($0.0, $0.1) } as CFArray, locations: stops.map { $0.2 })!
    context.drawRadialGradient(g, startCenter: from, startRadius: start, endCenter: to, endRadius: radius, options: [.drawsAfterEndLocation])
}

// Burnt orange cloth under a lamp
let lamp = CGPoint(x: s * 0.42, y: s * 0.66)
radial([(0xFFB52E, 1, 0), (0xEE7F0A, 1, 0.34), (0xA8470A, 1, 0.68), (0x2A1208, 1, 1)], lamp, lamp, s * 0.92)
var seed: UInt64 = 9
func random() -> CGFloat {
    seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
    return CGFloat(seed >> 40) / CGFloat(1 << 24)
}
for k in 0..<26_000 {
    context.setFillColor(color(k % 2 == 0 ? 0xFFFFFF : 0x000000, 0.012 + 0.03 * random()))
    context.fill(CGRect(x: random() * s, y: random() * s, width: 2 + 7 * random(), height: 1.6))
}

// The cue comes in from the corner, behind the ball
context.saveGState()
context.translateBy(x: s * 0.5, y: s * 0.47)
context.rotate(by: .pi * 0.25)
context.setShadow(offset: CGSize(width: 14, height: -26), blur: 34, color: color(0x000000, 0.55))
let cue = CGMutablePath()
cue.addLines(between: [CGPoint(x: -900, y: -38), CGPoint(x: -330, y: -24), CGPoint(x: -330, y: 24), CGPoint(x: -900, y: 38)])
cue.closeSubpath()
context.addPath(cue)
context.setFillColor(color(0xE9C58B))
context.fillPath()
context.setShadow(offset: .zero, blur: 0, color: nil)
context.addPath(cue)
context.clip()
let wood = CGGradient(colorsSpace: space, colors: [color(0x7A4A1E), color(0xF8E2B4), color(0xE0B477), color(0x6E3F18)] as CFArray, locations: [0, 0.6, 0.78, 1])!
context.drawLinearGradient(wood, start: CGPoint(x: 0, y: -34), end: CGPoint(x: 0, y: 34), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
context.restoreGState()

// The shadow and the ball
let centre = CGPoint(x: s * 0.53, y: s * 0.49)
let r = s * 0.345
radial([(0x000000, 0.75, 0), (0x000000, 0.6, 0.72), (0x000000, 0, 1)], CGPoint(x: centre.x + 44, y: centre.y - 74), CGPoint(x: centre.x + 44, y: centre.y - 74), r * 1.24)
context.saveGState()
context.addEllipse(in: CGRect(x: centre.x - r, y: centre.y - r, width: 2 * r, height: 2 * r))
context.clip()
let light = CGPoint(x: centre.x - r * 0.36, y: centre.y + r * 0.42)
radial([(0x54545E, 1, 0), (0x24242A, 1, 0.3), (0x0C0C10, 1, 0.68), (0x040405, 1, 1)], light, light, r * 1.6)
// The cloth reflected on the lower edge
radial([(0xF98A0C, 0, 0), (0xF98A0C, 0, 0.83), (0xF98A0C, 0.55, 1)], CGPoint(x: centre.x - r * 0.04, y: centre.y + r * 0.12), centre, r * 1.06)

// The disc with the 8, a little turned
context.saveGState()
context.translateBy(x: centre.x + r * 0.04, y: centre.y - r * 0.02)
context.rotate(by: -0.12)
let d = r * 0.52
context.addEllipse(in: CGRect(x: -d, y: -d * 0.97, width: 2 * d, height: 2 * d * 0.97))
context.clip()
radial([(0xFFFFFF, 1, 0), (0xF7F0E0, 1, 0.6), (0xD9CDB4, 1, 1)], CGPoint(x: -d * 0.3, y: d * 0.4), CGPoint(x: -d * 0.3, y: d * 0.4), d * 1.7)
NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
let base = NSFont.systemFont(ofSize: d * 1.5, weight: .heavy)
let font = NSFont(descriptor: base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor, size: d * 1.5) ?? base
let text = NSAttributedString(string: "8", attributes: [.font: font, .foregroundColor: NSColor(white: 0.05, alpha: 1)])
let box = text.size()
text.draw(at: CGPoint(x: -box.width / 2, y: -box.height / 2))
context.restoreGState()

// Highlights: the lamp, and a soft one around it
let spot = CGPoint(x: centre.x - r * 0.40, y: centre.y + r * 0.56)
radial([(0xFFFFFF, 0.5, 0), (0xFFFFFF, 0, 1)], spot, spot, r * 0.62)
context.translateBy(x: spot.x, y: spot.y)
context.rotate(by: 0.62)
context.scaleBy(x: 1, y: 0.52)
radial([(0xFFFFFF, 1, 0), (0xFFFFFF, 0.95, 0.5), (0xFFFFFF, 0, 1)], .zero, .zero, r * 0.27)
context.restoreGState()

let image = NSBitmapImageRep(cgImage: context.makeImage()!)
let png = image.representation(using: .png, properties: [:])!
for path in ["docs/icon.png", "AllSnookers/Assets.xcassets/AppIcon.appiconset/AppIcon.png", "AllSnookers/Assets.xcassets/Logo.imageset/Logo.png"] {
    try! png.write(to: URL(fileURLWithPath: path))
}
