import SwiftUI
import UIKit
import simd

// MARK: - Colours of the collection

struct RGB: Equatable {
    var r: Double, g: Double, b: Double

    init(_ hex: UInt32) {
        r = Double((hex >> 16) & 0xFF) / 255
        g = Double((hex >> 8) & 0xFF) / 255
        b = Double(hex & 0xFF) / 255
    }

    init(_ r: Double, _ g: Double, _ b: Double) { (self.r, self.g, self.b) = (r, g, b) }

    var ui: UIColor { UIColor(red: r, green: g, blue: b, alpha: 1) }
    var color: Color { Color(.sRGB, red: r, green: g, blue: b) }
    var simd: vector_float3 { vector_float3(Float(r), Float(g), Float(b)) }

    func mix(_ o: RGB, _ k: Double) -> RGB { RGB(r + (o.r - r) * k, g + (o.g - g) * k, b + (o.b - b) * k) }
    func lighter(_ k: Double) -> RGB { mix(RGB(1, 1, 1), k) }
    func darker(_ k: Double) -> RGB { mix(RGB(0, 0, 0), k) }
}

extension ClothItem {
    var rgb: RGB {
        switch self {
        case .green: return RGB(0x13804A)
        case .tournament: return RGB(0x1B6FA8)
        case .bordeaux: return RGB(0x7C1F33)
        case .anthracite: return RGB(0x474C55)
        case .amber: return RGB(0xB4651A)
        case .night: return RGB(0x2B2A5E)
        }
    }
}

extension CueItem {
    /// Shaft, butt and ring.
    var rgb: (shaft: RGB, butt: RGB, ring: RGB) {
        switch self {
        case .house: return (RGB(0xE3BE86), RGB(0x6B3A1C), RGB(0xE8E2D4))
        case .ash: return (RGB(0xEAD2A4), RGB(0x2A1A12), RGB(0xC79B52))
        case .ember: return (RGB(0xE9C58B), RGB(0xC4470E), RGB(0xFCBB00))
        case .midnight: return (RGB(0xD9C6A0), RGB(0x151B3D), RGB(0x8FA6FF))
        case .olive: return (RGB(0xE0C48F), RGB(0x6C6A2C), RGB(0xD8CF8A))
        case .ivory: return (RGB(0xF1E6CE), RGB(0xEDE6D6), RGB(0xB98A3E))
        case .carbon: return (RGB(0x2B2E34), RGB(0x111215), RGB(0xF99C00))
        case .champion: return (RGB(0xF0D9A2), RGB(0x5A1020), RGB(0xFFD45A))
        }
    }
}

// MARK: - Balls

/// How one ball looks. The same description feeds the shader of the table and the small drawings of the interface.
struct BallLook: Equatable {
    enum Pattern: Equatable { case solid, striped, spotted }

    var base: RGB
    var pattern = Pattern.solid
    /// Number or symbol printed on the ball, if any.
    var mark: String?
    var white = RGB(0xF7F2E6)

    private static func palette(_ set: BallSetItem) -> [RGB] {
        // 1 to 8: yellow, blue, red, purple, orange, green, brown, black.
        switch set {
        case .classic: return [0xF6B81A, 0x1B4FC4, 0xD8261C, 0x5B2A8C, 0xF26A1B, 0x0E7A45, 0x7E1F23, 0x111114].map { RGB($0) }
        case .vintage: return [0xD9A441, 0x35507E, 0xA63A2C, 0x5C4067, 0xC56F35, 0x4C6B45, 0x6A3527, 0x1D1917].map { RGB($0) }
        case .marble: return [0xFFCB45, 0x2C6FE0, 0xE7343A, 0x7A3FC0, 0xFF8433, 0x1C9C63, 0x9A3038, 0x17181D].map { RGB($0) }
        case .pastel: return [0xFFD97A, 0x86B6F5, 0xF58E8E, 0xBDA0E8, 0xFFB27A, 0x8FD3A8, 0xC99083, 0x2B2D36].map { RGB($0) }
        case .onyx: return [0xE8A90C, 0x0F3FA8, 0xB41313, 0x45167A, 0xD9520B, 0x075C33, 0x5E1216, 0x050506].map { RGB($0) }
        }
    }

    static func of(_ id: Int, mode: GameMode, set: BallSetItem, colourBlind: Bool) -> BallLook {
        let white: RGB
        switch set {
        case .vintage: white = RGB(0xEADFC3)
        case .onyx: white = RGB(0x2A2B31)
        default: white = RGB(0xF7F2E6)
        }
        if id == 0 { return BallLook(base: set == .vintage ? RGB(0xF0E6CC) : RGB(0xFBF8F0), pattern: .spotted) }
        let colours = palette(set)
        switch mode {
        case .snooker:
            let value = Snooker.value(id)
            let table: [RGB]
            if set == .pastel {
                table = [0xE85D5D, 0xFFE07A, 0x5DB98A, 0xA87B5C, 0x7AA8F0, 0xFFB5C9, 0x2B2D36].map { RGB($0) }
            } else if set == .vintage {
                table = [0x9E2A22, 0xD9B44A, 0x2F6B4A, 0x6E4527, 0x35599A, 0xDB9AA0, 0x1D1917].map { RGB($0) }
            } else {
                table = [0xC4161C, 0xF7CF1D, 0x0B6B3C, 0x7A4420, 0x1A55C8, 0xF48FB0, 0x101013].map { RGB($0) }
            }
            return BallLook(base: table[value - 1], mark: colourBlind && value > 1 ? "\(value)" : nil)
        case .blackball:
            if id == 8 { return BallLook(base: colours[7], mark: "8", white: RGB(0xF7F2E6)) }
            return BallLook(base: id < 8 ? colours[2] : colours[0], mark: colourBlind ? (id < 8 ? "▲" : "■") : nil)
        case .carom:
            return id == 1 ? BallLook(base: RGB(0xF7C51E), pattern: .spotted) : BallLook(base: RGB(0xC4161C))
        default:
            let i = (id - 1) % 8
            return BallLook(base: colours[i], pattern: id > 8 ? .striped : .solid, mark: "\(id)", white: white)
        }
    }

    /// The disc with the number, for the shader. Clear outside the disc.
    func faceImage(size: CGFloat = 128) -> UIImage? {
        guard let mark else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format).image { _ in
            let disc = CGRect(x: 2, y: 2, width: size - 4, height: size - 4)
            RGB(0xF7F2E6).ui.setFill()
            UIBezierPath(ovalIn: disc).fill()
            BallLook.draw(mark, in: disc, color: UIColor(white: 0.07, alpha: 1))
        }
    }

    static func draw(_ mark: String, in rect: CGRect, color: UIColor) {
        let base = UIFont.systemFont(ofSize: rect.height * (mark.count > 1 ? 0.62 : 0.74), weight: .heavy)
        let font = base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: 0) } ?? base
        let text = NSAttributedString(string: mark, attributes: [.font: font, .foregroundColor: color])
        let s = text.size()
        text.draw(at: CGPoint(x: rect.midX - s.width / 2, y: rect.midY - s.height / 2))
        if mark == "6" || mark == "9" {
            color.setFill()
            UIBezierPath(rect: CGRect(x: rect.midX - rect.width * 0.14, y: rect.midY + rect.height * 0.31,
                                      width: rect.width * 0.28, height: rect.height * 0.055)).fill()
        }
    }
}

/// A small ball for the scoreboard, the cards and the collection.
struct BallIcon: View {
    let look: BallLook
    var size: CGFloat = 22
    var dimmed = false

    var body: some View {
        Canvas { context, canvas in
            BallPainter.draw(look, in: CGRect(origin: .zero, size: canvas).insetBy(dx: 0.5, dy: 0.5), context: context)
        }
        .frame(width: size, height: size)
        .opacity(dimmed ? 0.28 : 1)
        .accessibilityHidden(true)
    }
}

enum BallPainter {
    static func draw(_ look: BallLook, in rect: CGRect, context: GraphicsContext, turn: Double = 0) {
        var c = context
        let circle = Path(ellipseIn: rect)
        let r = rect.width / 2
        c.clip(to: circle)
        let main = look.pattern == .striped ? look.white : look.base
        c.fill(circle, with: .color(main.color))
        if look.pattern == .striped {
            c.fill(Path(CGRect(x: rect.minX, y: rect.midY - r * 0.56, width: rect.width, height: r * 1.12)), with: .color(look.base.color))
        }
        if look.pattern == .spotted {
            let a = turn
            for k in 0..<3 {
                let angle = a + Double(k) * 2.1
                let p = CGPoint(x: rect.midX + cos(angle) * r * 0.5, y: rect.midY + sin(angle) * r * 0.5)
                c.fill(Path(ellipseIn: CGRect(x: p.x - r * 0.12, y: p.y - r * 0.12, width: r * 0.24, height: r * 0.24)), with: .color(RGB(0xC4161C).color))
            }
        }
        if let mark = look.mark {
            let disc = CGRect(x: rect.midX - r * 0.5, y: rect.midY - r * 0.5, width: r, height: r)
            c.fill(Path(ellipseIn: disc), with: .color(RGB(0xF7F2E6).color))
            if r > 6 {
                let text = Text(mark).font(.system(size: r * (mark.count > 1 ? 0.62 : 0.76), weight: .heavy, design: .rounded)).foregroundStyle(Color(white: 0.07))
                c.draw(text, at: CGPoint(x: rect.midX, y: rect.midY))
            }
        }
        // Shade at the edge and the lamp on top.
        c.fill(circle, with: .radialGradient(Gradient(stops: [
            .init(color: .clear, location: 0.35), .init(color: .black.opacity(0.18), location: 0.75), .init(color: .black.opacity(0.55), location: 1),
        ]), center: CGPoint(x: rect.midX - r * 0.2, y: rect.midY - r * 0.28), startRadius: 0, endRadius: r * 1.3))
        let glow = CGRect(x: rect.midX - r * 0.62, y: rect.midY - r * 0.78, width: r * 0.72, height: r * 0.5)
        c.fill(Path(ellipseIn: glow), with: .radialGradient(Gradient(colors: [.white.opacity(0.95), .white.opacity(0)]),
                                                            center: CGPoint(x: glow.midX, y: glow.midY), startRadius: 0, endRadius: r * 0.36))
    }
}

// MARK: - The table, drawn in code

enum TableArt {
    /// The table seen from above, lying along x. `scale` is pixels per metre.
    static func image(_ kind: TableKind, cloth: RGB, scale s: CGFloat) -> UIImage {
        let geometry = TableGeometry.of(kind)
        let spec = geometry.spec
        let border = TableGeometry.border
        let w = (spec.length + 2 * border) * s, h = (spec.width + 2 * border) * s
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        func pt(_ v: Vec) -> CGPoint { CGPoint(x: w / 2 + v.x * s, y: h / 2 - v.y * s) }

        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: format).image { renderer in
            let c = renderer.cgContext
            let space = CGColorSpaceCreateDeviceRGB()
            let all = CGRect(x: 0, y: 0, width: w, height: h)
            let inner = all.insetBy(dx: TableGeometry.frameWidth * s, dy: TableGeometry.frameWidth * s)
            let nose = CGRect(x: w / 2 - spec.halfLength * s, y: h / 2 - spec.halfWidth * s, width: spec.length * s, height: spec.width * s)
            let outline = UIBezierPath(roundedRect: all.insetBy(dx: 1, dy: 1), cornerRadius: 0.085 * s)

            // Wood
            c.saveGState()
            outline.addClip()
            drawWood(c, all, space, s)
            c.restoreGState()
            UIColor(white: 1, alpha: 0.16).setStroke()
            outline.lineWidth = max(1, 0.004 * s)
            outline.stroke()

            // A thin brass line between wood and rubber
            let brass = UIBezierPath(roundedRect: inner.insetBy(dx: -0.006 * s, dy: -0.006 * s), cornerRadius: 0.02 * s)
            RGB(0xB9822E).ui.setStroke()
            brass.lineWidth = 0.004 * s
            brass.stroke()

            // Cloth
            c.saveGState()
            c.clip(to: inner)
            cloth.darker(0.18).ui.setFill()
            c.fill(inner)
            cloth.ui.setFill()
            c.fill(nose)
            weave(c, inner, s)
            drawMarks(c, spec, s, pt)
            c.restoreGState()

            // Cushions, with their shadow on the bed
            for outlinePoints in geometry.cushions {
                let path = UIBezierPath()
                path.move(to: pt(outlinePoints[0]))
                for p in outlinePoints.dropFirst() { path.addLine(to: pt(p)) }
                path.close()
                c.saveGState()
                c.setShadow(offset: .zero, blur: 0.030 * s, color: UIColor(white: 0, alpha: 0.62).cgColor)
                cloth.darker(0.10).ui.setFill()
                path.fill()
                c.restoreGState()
                c.saveGState()
                path.addClip()
                let centre = outlinePoints.reduce(Vec.zero, +) / Double(outlinePoints.count)
                let vertical = abs(centre.x) > spec.halfLength - 0.02
                let out = vertical ? Vec(centre.x > 0 ? 1 : -1, 0) : Vec(0, centre.y > 0 ? 1 : -1)
                let from = vertical ? Vec(out.x * spec.halfLength, 0) : Vec(0, out.y * spec.halfWidth)
                let colours = [cloth.lighter(0.26).ui.cgColor, cloth.lighter(0.05).ui.cgColor, cloth.darker(0.38).ui.cgColor] as CFArray
                if let g = CGGradient(colorsSpace: space, colors: colours, locations: [0, 0.28, 1]) {
                    c.drawLinearGradient(g, start: pt(from), end: pt(from + out * TableGeometry.cushionDepth), options: [.drawsAfterEndLocation, .drawsBeforeStartLocation])
                }
                c.restoreGState()
                cloth.lighter(0.42).ui.withAlphaComponent(0.55).setStroke()
                path.lineWidth = max(0.7, 0.002 * s)
                path.stroke()
            }

            for hole in geometry.pockets { drawPocket(c, hole, s, pt, space) }
            drawDiamonds(c, spec, s, pt)

            // The lamp over the table
            c.saveGState()
            outline.addClip()
            c.setBlendMode(.softLight)
            let warm = [UIColor(red: 1, green: 0.93, blue: 0.74, alpha: 0.85).cgColor, UIColor(red: 1, green: 0.9, blue: 0.7, alpha: 0.28).cgColor, UIColor(white: 0, alpha: 0).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: space, colors: warm, locations: [0, 0.5, 1]) {
                for x in [-0.26, 0.0, 0.26] {
                    let p = pt(Vec(spec.length * x, 0))
                    c.drawRadialGradient(g, startCenter: p, startRadius: 0, endCenter: p, endRadius: spec.width * 0.72 * s, options: [])
                }
            }
            c.setBlendMode(.multiply)
            let dark = [UIColor(white: 1, alpha: 0).cgColor, UIColor(white: 0.35, alpha: 0.28).cgColor, UIColor(white: 0.05, alpha: 0.62).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: space, colors: dark, locations: [0.45, 0.78, 1]) {
                c.translateBy(x: w / 2, y: h / 2)
                c.scaleBy(x: w / h, y: 1)
                c.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: h * 0.74, options: [.drawsAfterEndLocation])
            }
            c.restoreGState()
        }
    }

    private static func drawWood(_ c: CGContext, _ rect: CGRect, _ space: CGColorSpace, _ s: CGFloat) {
        let base = [RGB(0x6A3A1B).ui.cgColor, RGB(0x4A2410).ui.cgColor, RGB(0x5C3016).ui.cgColor] as CFArray
        if let g = CGGradient(colorsSpace: space, colors: base, locations: [0, 0.5, 1]) {
            c.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: rect.height), options: [])
        }
        var rng = SeededRandom(seed: 77)
        let width = TableGeometry.frameWidth * s * 1.1
        func grain(along horizontal: Bool, offset: CGFloat) {
            for _ in 0..<46 {
                let across = offset + CGFloat(rng.unit()) * width
                let length = horizontal ? rect.width : rect.height
                let path = UIBezierPath()
                let wave = CGFloat(rng.range(0.001, 0.006)) * s
                let phase = rng.range(0, 6)
                for k in 0...24 {
                    let t = CGFloat(k) / 24 * length
                    let d = across + CGFloat(sin(Double(k) * 0.5 + phase)) * wave
                    let p = horizontal ? CGPoint(x: t, y: d) : CGPoint(x: d, y: t)
                    if k == 0 { path.move(to: p) } else { path.addLine(to: p) }
                }
                path.lineWidth = CGFloat(rng.range(0.4, 1.6)) * s / 700
                (rng.unit() < 0.6 ? RGB(0x2A1207) : RGB(0xA5632F)).ui.withAlphaComponent(CGFloat(rng.range(0.10, 0.34))).setStroke()
                path.stroke()
            }
        }
        // Mitred corners: long rails first, the short ones clipped to their trapezoids.
        grain(along: true, offset: 0)
        grain(along: true, offset: rect.height - width)
        for left in [true, false] {
            c.saveGState()
            let x0: CGFloat = left ? 0 : rect.width, x1 = left ? width : rect.width - width
            let clip = UIBezierPath()
            clip.move(to: CGPoint(x: x0, y: 0))
            clip.addLine(to: CGPoint(x: x1, y: width))
            clip.addLine(to: CGPoint(x: x1, y: rect.height - width))
            clip.addLine(to: CGPoint(x: x0, y: rect.height))
            clip.close()
            clip.addClip()
            RGB(0x57301A).ui.setFill()
            c.fill(rect)
            grain(along: false, offset: left ? 0 : rect.width - width)
            c.restoreGState()
        }
        // Soft bevel
        let shine = [UIColor(white: 1, alpha: 0.22).cgColor, UIColor(white: 1, alpha: 0).cgColor] as CFArray
        if let g = CGGradient(colorsSpace: space, colors: shine, locations: [0, 1]) {
            let d = 0.035 * s
            c.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: d), options: [])
            c.drawLinearGradient(g, start: .zero, end: CGPoint(x: d, y: 0), options: [])
        }
    }

    private static func weave(_ c: CGContext, _ rect: CGRect, _ s: CGFloat) {
        var rng = SeededRandom(seed: 5)
        let count = Int(rect.width * rect.height / 260)
        c.saveGState()
        for k in 0..<min(count, 9000) {
            let x = rect.minX + CGFloat(rng.unit()) * rect.width, y = rect.minY + CGFloat(rng.unit()) * rect.height
            c.setFillColor(UIColor(white: k % 2 == 0 ? 1 : 0, alpha: CGFloat(rng.range(0.015, 0.05))).cgColor)
            c.fill(CGRect(x: x, y: y, width: CGFloat(rng.range(1, 4)), height: 1))
        }
        c.restoreGState()
    }

    private static func drawMarks(_ c: CGContext, _ spec: TableSpec, _ s: CGFloat, _ pt: (Vec) -> CGPoint) {
        let chalk = UIColor(white: 1, alpha: 0.42)
        chalk.setStroke()
        chalk.setFill()
        func dot(_ v: Vec) {
            let p = pt(v), r = 0.0055 * s
            UIBezierPath(ovalIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)).fill()
        }
        func line(_ x: Double) {
            let path = UIBezierPath()
            path.move(to: pt(Vec(x, -spec.halfWidth)))
            path.addLine(to: pt(Vec(x, spec.halfWidth)))
            path.lineWidth = max(1, 0.0026 * s)
            path.stroke()
        }
        switch spec.kind {
        case .snooker:
            line(spec.baulkX)
            let d = UIBezierPath(arcCenter: pt(Vec(spec.baulkX, 0)), radius: spec.dRadius * s, startAngle: .pi / 2, endAngle: .pi * 1.5, clockwise: true)
            d.lineWidth = max(1, 0.0026 * s)
            d.stroke()
            for v in 2...7 { dot(spec.colourSpot(v)) }
        case .carom:
            for x in [-0.25, 0, 0.25] { dot(Vec(spec.length * x, 0)) }
        default:
            line(spec.baulkX)
            dot(spec.footSpot)
        }
    }

    private static func drawPocket(_ c: CGContext, _ hole: Pocket, _ s: CGFloat, _ pt: (Vec) -> CGPoint, _ space: CGColorSpace) {
        let p = pt(hole.centre)
        let r = hole.radius * s
        let rim = r * 1.26
        // Leather around the hole, only on the wood side.
        c.saveGState()
        let leather = UIBezierPath(arcCenter: p, radius: rim, startAngle: 0, endAngle: 2 * .pi, clockwise: true)
        let out = CGPoint(x: hole.outward.x, y: -hole.outward.y)
        let side = UIBezierPath()
        let q = CGPoint(x: -out.y, y: out.x)
        let start = CGPoint(x: p.x - out.x * r * 0.25, y: p.y - out.y * r * 0.25)
        side.move(to: CGPoint(x: start.x + q.x * r * 2, y: start.y + q.y * r * 2))
        side.addLine(to: CGPoint(x: start.x - q.x * r * 2, y: start.y - q.y * r * 2))
        side.addLine(to: CGPoint(x: start.x - q.x * r * 2 + out.x * r * 4, y: start.y - q.y * r * 2 + out.y * r * 4))
        side.addLine(to: CGPoint(x: start.x + q.x * r * 2 + out.x * r * 4, y: start.y + q.y * r * 2 + out.y * r * 4))
        side.close()
        side.addClip()
        RGB(0x1B1210).ui.setFill()
        leather.fill()
        RGB(0xC08A35).ui.withAlphaComponent(0.75).setStroke()
        leather.lineWidth = max(1, r * 0.05)
        leather.stroke()
        // Stitches
        let stitches = UIBezierPath(arcCenter: p, radius: r * 1.14, startAngle: 0, endAngle: 2 * .pi, clockwise: true)
        stitches.setLineDash([r * 0.09, r * 0.09], count: 2, phase: 0)
        RGB(0xD9A65B).ui.withAlphaComponent(0.5).setStroke()
        stitches.lineWidth = max(0.6, r * 0.03)
        stitches.stroke()
        c.restoreGState()

        // The hole, with the net barely visible
        c.saveGState()
        UIBezierPath(ovalIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)).addClip()
        let colours = [RGB(0x030303).ui.cgColor, RGB(0x060505).ui.cgColor, RGB(0x1C1512).ui.cgColor] as CFArray
        if let g = CGGradient(colorsSpace: space, colors: colours, locations: [0, 0.7, 1]) {
            c.drawRadialGradient(g, startCenter: p, startRadius: 0, endCenter: p, endRadius: r, options: [.drawsAfterEndLocation])
        }
        UIColor(white: 1, alpha: 0.07).setStroke()
        for k in -3...3 {
            for flip in [CGFloat(1), -1] {
                let net = UIBezierPath()
                let o = CGFloat(k) * r * 0.36
                net.move(to: CGPoint(x: p.x + o - r * flip, y: p.y - r))
                net.addLine(to: CGPoint(x: p.x + o + r * flip, y: p.y + r))
                net.lineWidth = max(0.6, r * 0.035)
                net.stroke()
            }
        }
        c.restoreGState()
    }

    private static func drawDiamonds(_ c: CGContext, _ spec: TableSpec, _ s: CGFloat, _ pt: (Vec) -> CGPoint) {
        guard spec.kind != .snooker && spec.kind != .blackball else { return }
        let d = TableGeometry.cushionDepth + TableGeometry.frameWidth * 0.52
        var spots: [Vec] = []
        for k in 1...7 where k != 4 || spec.kind == .carom {
            let x = -spec.halfLength + spec.length * Double(k) / 8
            spots += [Vec(x, spec.halfWidth + d), Vec(x, -spec.halfWidth - d)]
        }
        for k in 1...3 {
            let y = -spec.halfWidth + spec.width * Double(k) / 4
            spots += [Vec(spec.halfLength + d, y), Vec(-spec.halfLength - d, y)]
        }
        for v in spots {
            let p = pt(v), r = 0.011 * s
            let path = UIBezierPath()
            path.move(to: CGPoint(x: p.x, y: p.y - r))
            path.addLine(to: CGPoint(x: p.x + r * 0.7, y: p.y))
            path.addLine(to: CGPoint(x: p.x, y: p.y + r))
            path.addLine(to: CGPoint(x: p.x - r * 0.7, y: p.y))
            path.close()
            RGB(0xF3E7C9).ui.setFill()
            path.fill()
        }
    }

    /// The cue along x, with the tip at the right end.
    static func cue(_ item: CueItem, length: CGFloat, thickness t: CGFloat) -> UIImage {
        let (shaft, butt, ring) = item.rgb
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        return UIGraphicsImageRenderer(size: CGSize(width: length, height: t), format: format).image { renderer in
            let c = renderer.cgContext
            let space = CGColorSpaceCreateDeviceRGB()
            let body = UIBezierPath()
            let thin = t * 0.42
            body.move(to: CGPoint(x: 2, y: 0.5))
            body.addLine(to: CGPoint(x: length - 2, y: (t - thin) / 2))
            body.addLine(to: CGPoint(x: length - 2, y: (t + thin) / 2))
            body.addLine(to: CGPoint(x: 2, y: t - 0.5))
            body.close()
            body.addClip()
            func fill(_ rgb: RGB, _ from: CGFloat, _ to: CGFloat) {
                let colours = [rgb.darker(0.45).ui.cgColor, rgb.lighter(0.30).ui.cgColor, rgb.ui.cgColor, rgb.darker(0.5).ui.cgColor] as CFArray
                guard let g = CGGradient(colorsSpace: space, colors: colours, locations: [0, 0.32, 0.6, 1]) else { return }
                c.saveGState()
                c.clip(to: CGRect(x: from * length, y: 0, width: (to - from) * length, height: t))
                c.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: t), options: [])
                c.restoreGState()
            }
            fill(shaft, 0.3, 1)
            fill(butt, 0, 0.44)
            // Splices
            for k in 0..<2 {
                let y0 = t * (0.28 + 0.42 * CGFloat(k))
                let splice = UIBezierPath()
                splice.move(to: CGPoint(x: length * 0.44, y: y0 - t * 0.16))
                splice.addLine(to: CGPoint(x: length * 0.56, y: y0))
                splice.addLine(to: CGPoint(x: length * 0.44, y: y0 + t * 0.16))
                splice.close()
                butt.ui.setFill()
                splice.fill()
            }
            fill(ring, 0.435, 0.445)
            fill(ring, 0.16, 0.168)
            fill(ring, 0.03, 0.036)
            fill(RGB(0x15100D), 0, 0.008)
            fill(RGB(0xF4EBD8), 0.972, 0.990)
            fill(RGB(0x3D7FB8), 0.990, 1)
        }
    }
}
