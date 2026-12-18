import SwiftUI

/// A rival, or the player, drawn in code.
struct Portrait: View {
    let rival: RivalID?
    var size: CGFloat = 56
    var second = false

    var body: some View {
        Canvas { c, s in Portrait.draw(c, s, rival, second) }
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.22), lineWidth: max(1, size / 48)))
            .accessibilityHidden(true)
    }

    private static func draw(_ context: GraphicsContext, _ s: CGSize, _ rival: RivalID?, _ second: Bool) {
        var c = context
        c.scaleBy(x: s.width / 100, y: s.height / 100)
        func fill(_ path: Path, _ hex: UInt32, _ o: Double = 1) { c.fill(path, with: .color(Color(hex: hex, opacity: o))) }
        func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Path { Path(ellipseIn: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h)) }
        func line(_ points: [(Double, Double)], _ hex: UInt32, _ width: Double) {
            var p = Path()
            p.move(to: CGPoint(x: points[0].0, y: points[0].1))
            if points.count == 3 {
                p.addQuadCurve(to: CGPoint(x: points[2].0, y: points[2].1), control: CGPoint(x: points[1].0, y: points[1].1))
            } else {
                for q in points.dropFirst() { p.addLine(to: CGPoint(x: q.0, y: q.1)) }
            }
            c.stroke(p, with: .color(Color(hex: hex)), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
        func shape(_ points: [(Double, Double)]) -> Path {
            Path { p in
                p.move(to: CGPoint(x: points[0].0, y: points[0].1))
                for q in points.dropFirst() { p.addLine(to: CGPoint(x: q.0, y: q.1)) }
                p.closeSubpath()
            }
        }

        let back: (UInt32, UInt32), skin: UInt32, shirt: UInt32, hair: UInt32
        switch rival {
        case .faisca: (back, skin, shirt, hair) = ((0xFF9A2E, 0xB13A0B), 0xE0A57C, 0x1C1C24, 0xC2410C)
        case .muralha: (back, skin, shirt, hair) = ((0x5E7FA6, 0x22344E), 0xC98F68, 0x32415A, 0x2A211C)
        case .tabelas: (back, skin, shirt, hair) = ((0x4FA07A, 0x17432F), 0xEBC09A, 0x7A2E2E, 0xD9D4CB)
        case .mestre: (back, skin, shirt, hair) = ((0x8C5BB5, 0x2E1846), 0x8D5A3C, 0x151217, 0x18120F)
        case nil: (back, skin, shirt, hair) = second ? ((0x6AA7D8, 0x1D3F63), 0xD9A27B, 0xF7F3EA, 0x3A2A20) : ((0xFCBB00, 0xC45F00), 0xE7B48C, 0x0A0A0F, 0x40291A)
        }
        c.fill(Path(CGRect(x: 0, y: 0, width: 100, height: 100)), with: .linearGradient(Gradient(colors: [Color(hex: back.0), Color(hex: back.1)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: 100)))

        // Shoulders, neck, head
        fill(Path(roundedRect: CGRect(x: 14, y: 76, width: 72, height: 50), cornerRadius: 24), shirt)
        fill(Path(roundedRect: CGRect(x: 41, y: 60, width: 18, height: 24), cornerRadius: 8), skin)
        fill(oval(50, 78, 20, 8), 0x000000, 0.15)
        fill(oval(29, 50, 8, 12), skin)
        fill(oval(71, 50, 8, 12), skin)
        fill(oval(50, 48, 42, 50), skin)

        func eyes(_ y: Double = 48, _ hex: UInt32 = 0x1B1412) {
            fill(oval(41, y, 5, 6), hex)
            fill(oval(59, y, 5, 6), hex)
            fill(oval(42, y - 1.2, 1.8, 1.8), 0xFFFFFF)
            fill(oval(60, y - 1.2, 1.8, 1.8), 0xFFFFFF)
        }
        switch rival {
        case .faisca:
            // Hair like a flame, one raised eyebrow, a grin
            fill(shape([(28, 42), (24, 26), (34, 30), (36, 12), (46, 24), (54, 8), (58, 24), (70, 14), (68, 30), (77, 28), (72, 43), (62, 33), (50, 30), (38, 33)]), hair)
            eyes()
            line([(35, 41), (41, 38), (46, 41)], hair, 3)
            line([(54, 38), (60, 34), (66, 37)], hair, 3)
            line([(40, 60), (51, 70), (61, 58)], 0x7A2A1A, 3)
            fill(shape([(40, 80), (50, 92), (60, 80), (60, 100), (40, 100)]), 0xF97316)
        case .muralha:
            // Square beard, flat cap, steady look
            fill(Path(roundedRect: CGRect(x: 29, y: 52, width: 42, height: 24), cornerRadius: 10), hair)
            fill(oval(50, 60, 18, 7), skin)
            line([(44, 61), (50, 62), (56, 61)], 0x5A2E22, 2.6)
            eyes(46)
            line([(35, 40), (46, 41)], hair, 3.6)
            line([(54, 41), (65, 40)], hair, 3.6)
            fill(Path(roundedRect: CGRect(x: 25, y: 20, width: 50, height: 16), cornerRadius: 9), 0x1E2A3C)
            fill(Path(roundedRect: CGRect(x: 20, y: 32, width: 46, height: 5), cornerRadius: 2.5), 0x141D2B)
        case .tabelas:
            // Grey hair, round glasses, moustache, bow tie
            fill(oval(30, 38, 14, 22), hair)
            fill(oval(70, 38, 14, 22), hair)
            fill(oval(50, 27, 38, 14), hair)
            eyes()
            for x in [41.0, 59.0] { c.stroke(oval(x, 48, 15, 15), with: .color(Color(hex: 0x3A2A18)), lineWidth: 2) }
            line([(48.5, 47), (51.5, 47)], 0x3A2A18, 2)
            line([(38, 62), (44, 57), (50, 60)], 0xF2EEE6, 4.5)
            line([(50, 60), (56, 57), (62, 62)], 0xF2EEE6, 4.5)
            fill(shape([(50, 84), (38, 78), (38, 90)]), 0xFCBB00)
            fill(shape([(50, 84), (62, 78), (62, 90)]), 0xFCBB00)
        case .mestre:
            // Long hair, earrings, velvet jacket
            fill(Path(roundedRect: CGRect(x: 23, y: 24, width: 54, height: 56), cornerRadius: 26), hair)
            fill(Path(roundedRect: CGRect(x: 41, y: 60, width: 18, height: 24), cornerRadius: 8), skin)
            fill(oval(50, 50, 40, 46), skin)
            fill(Path { p in
                p.move(to: CGPoint(x: 29, y: 48))
                p.addQuadCurve(to: CGPoint(x: 60, y: 24), control: CGPoint(x: 32, y: 22))
                p.addQuadCurve(to: CGPoint(x: 72, y: 50), control: CGPoint(x: 74, y: 28))
                p.addQuadCurve(to: CGPoint(x: 29, y: 48), control: CGPoint(x: 56, y: 30))
            }, hair)
            eyes(50)
            line([(36, 44), (41, 41.5), (46, 44)], hair, 2.4)
            line([(54, 44), (59, 41.5), (64, 44)], hair, 2.4)
            line([(43, 63), (50, 67), (57, 63)], 0xB3403A, 3.4)
            fill(oval(30, 61, 4, 4), 0xFFD45A)
            fill(oval(70, 61, 4, 4), 0xFFD45A)
            fill(shape([(30, 78), (50, 100), (34, 100), (14, 88)]), 0x5A1E78)
            fill(shape([(70, 78), (50, 100), (66, 100), (86, 88)]), 0x5A1E78)
        case nil:
            if second {
                fill(shape([(29, 44), (28, 28), (40, 20), (60, 20), (72, 28), (71, 44), (64, 32), (36, 32)]), hair)
            } else {
                fill(Path { p in
                    p.move(to: CGPoint(x: 28, y: 44))
                    p.addQuadCurve(to: CGPoint(x: 50, y: 19), control: CGPoint(x: 26, y: 20))
                    p.addQuadCurve(to: CGPoint(x: 72, y: 44), control: CGPoint(x: 76, y: 20))
                    p.addQuadCurve(to: CGPoint(x: 28, y: 44), control: CGPoint(x: 52, y: 24))
                }, hair)
            }
            eyes()
            line([(42, 61), (50, 66), (58, 61)], 0x7A3A28, 3)
            if !second { fill(shape([(42, 80), (50, 90), (58, 80), (54, 100), (46, 100)]), 0xF99C00) }
        }
        c.fill(Path(CGRect(x: 0, y: 0, width: 100, height: 100)), with: .linearGradient(
            Gradient(colors: [.white.opacity(0.14), .clear, .black.opacity(0.18)]), startPoint: .zero, endPoint: CGPoint(x: 60, y: 100)))
    }
}
