import SwiftUI

// The moving parts of the look: the room behind every screen, light that crosses gold, and things that arrive.

/// The room: green light, gold light and a few balls out of focus that drift by. Still with Reduce Motion or during a match.
struct ChromeBackground: View {
    @Environment(AppModel.self) private var app
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let balls: [(rgb: RGB, x: Double, y: Double, size: Double, pace: Double)] = [
        (RGB(0xF7CF1D), 0.10, 0.22, 0.11, 0.050), (RGB(0x1A55C8), 0.88, 0.34, 0.15, 0.037), (RGB(0xC4161C), 0.20, 0.68, 0.18, 0.031),
        (RGB(0xF48FB0), 0.82, 0.80, 0.12, 0.044), (RGB(0x12A05A), 0.52, 0.50, 0.20, 0.026), (RGB(0xF99C00), 0.62, 0.06, 0.09, 0.058),
    ]

    var body: some View {
        let dark = scheme == .dark
        TimelineView(.animation(minimumInterval: 1 / 24, paused: reduceMotion || app.session != nil)) { timeline in
            let t: Double = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in ChromeBackground.draw(context, size, t, dark) }
        }
        .background(LinearGradient(colors: [Palette.chrome2, Palette.chrome], startPoint: .top, endPoint: .bottom))
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private static func glow(_ c: GraphicsContext, _ p: CGPoint, _ radius: CGFloat, _ color: Color, _ strength: Double) {
        let rect = CGRect(x: p.x - radius, y: p.y - radius, width: 2 * radius, height: 2 * radius)
        let fade = Gradient(colors: [color.opacity(strength), color.opacity(0)])
        c.fill(Path(ellipseIn: rect), with: .radialGradient(fade, center: p, startRadius: 0, endRadius: radius))
    }

    private static func draw(_ c: GraphicsContext, _ size: CGSize, _ t: Double, _ dark: Bool) {
        let w: CGFloat = size.width, h: CGFloat = size.height
        let reach: CGFloat = max(w, h), small: CGFloat = min(w, h)
        let green = Color(hex: 0x14965A), deep = Color(hex: 0x0E7A45)
        let x1: CGFloat = 0.20 + 0.10 * CGFloat(sin(t * 0.11)), y1: CGFloat = 0.12 + 0.05 * CGFloat(cos(t * 0.09))
        let x2: CGFloat = 0.92 + 0.08 * CGFloat(cos(t * 0.13)), y2: CGFloat = 0.04 + 0.05 * CGFloat(sin(t * 0.10))
        let x3: CGFloat = 0.75 + 0.12 * CGFloat(sin(t * 0.07)), y3: CGFloat = 0.96 + 0.04 * CGFloat(cos(t * 0.12))
        glow(c, CGPoint(x: w * x1, y: h * y1), reach * 0.62, green, dark ? 0.34 : 0.20)
        glow(c, CGPoint(x: w * x2, y: h * y2), reach * 0.34, Palette.amber, dark ? 0.10 : 0.16)
        glow(c, CGPoint(x: w * x3, y: h * y3), reach * 0.55, deep, dark ? 0.26 : 0.14)
        let bright: Double = dark ? 0.17 : 0.22, soft: Double = dark ? 0.11 : 0.14
        for (k, b) in balls.enumerated() {
            let phase = Double(k) * 1.7
            let dx: CGFloat = CGFloat(b.x + 0.09 * sin(t * b.pace * 2.2 + phase))
            let dy: CGFloat = CGFloat(b.y + 0.07 * cos(t * b.pace * 1.7 + phase))
            let p = CGPoint(x: w * dx, y: h * dy)
            let r: CGFloat = small * CGFloat(b.size) / 2
            let rect = CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)
            let light = CGPoint(x: p.x - r * 0.3, y: p.y - r * 0.35)
            let stops: [Gradient.Stop] = [
                Gradient.Stop(color: b.rgb.lighter(0.5).color.opacity(bright), location: 0),
                Gradient.Stop(color: b.rgb.color.opacity(soft), location: 0.55),
                Gradient.Stop(color: b.rgb.color.opacity(0), location: 1),
            ]
            c.fill(Path(ellipseIn: rect), with: .radialGradient(Gradient(stops: stops), center: light, startRadius: 0, endRadius: r * 1.25))
        }
    }
}

/// A band of light that crosses a shape now and then.
struct Shine: View {
    var every = 4.2
    var strength = 0.5
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if !reduceMotion {
            TimelineView(.animation(minimumInterval: 1 / 40)) { timeline in
                GeometryReader { g in
                    let k = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: every) / every
                    let x = min(1, k / 0.28)
                    let band = max(24, g.size.width * 0.22)
                    LinearGradient(colors: [.clear, .white.opacity(strength), .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: band, height: g.size.height * 2.2)
                        .rotationEffect(.degrees(18))
                        .position(x: -band + x * (g.size.width + 2 * band), y: g.size.height / 2)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// A glossy ball with a symbol where the number would be.
struct BallBadge: View {
    let icon: String
    let rgb: RGB
    var size: CGFloat = 46

    var body: some View {
        ZStack {
            Circle().fill(RadialGradient(stops: [.init(color: rgb.lighter(0.35).color, location: 0), .init(color: rgb.color, location: 0.45), .init(color: rgb.darker(0.55).color, location: 1)],
                                         center: UnitPoint(x: 0.36, y: 0.28), startRadius: 0, endRadius: size * 0.78))
            Circle().fill(RGB(0xFBF7EC).color).frame(width: size * 0.60, height: size * 0.60)
            Image(systemName: icon).font(.system(size: size * 0.28, weight: .black)).foregroundStyle(Palette.ink)
            Ellipse().fill(LinearGradient(colors: [.white.opacity(0.85), .white.opacity(0)], startPoint: .top, endPoint: .bottom))
                .frame(width: size * 0.48, height: size * 0.24)
                .offset(x: -size * 0.09, y: -size * 0.33)
        }
        .frame(width: size, height: size)
        .shadow(color: rgb.darker(0.4).color.opacity(0.55), radius: size * 0.13, y: size * 0.09)
        .accessibilityHidden(true)
    }

    /// The colours of a snooker table, in order.
    static func colour(_ index: Int) -> RGB {
        [RGB(0xF7C51E), RGB(0xC4161C), RGB(0x12834A), RGB(0x1A55C8), RGB(0xEF7FA5), RGB(0x8A4F27), RGB(0x24252B), RGB(0xF2701D)][index % 8]
    }
}

/// A number that counts up when it shows.
struct CountUp: View {
    let value: Int
    var suffix = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 0

    var body: some View {
        Text("\(shown)\(suffix)")
            .contentTransition(.numericText(value: Double(shown)))
            .accessibilityLabel("\(value)\(suffix)")
            .task(id: value) {
                guard !reduceMotion, value > 0 else { shown = value; return }
                try? await Task.sleep(for: .milliseconds(220))
                for k in 1...10 {
                    withAnimation(.snappy(duration: 0.12)) { shown = value * k / 10 }
                    try? await Task.sleep(for: .milliseconds(45))
                }
                shown = value
            }
    }
}

/// Stars that land one after the other.
struct LandingStars: View {
    let count: Int
    var size: CGFloat = 42
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = 0

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { i in
                ZStack {
                    Image(systemName: "star").foregroundStyle(Palette.faintText)
                    if i < landed {
                        Image(systemName: "star.fill")
                            .foregroundStyle(LinearGradient(colors: [Color(hex: 0xFFE9A0), Palette.amber, Palette.orangeDeep], startPoint: .top, endPoint: .bottom))
                            .shadow(color: Palette.orange.opacity(0.7), radius: 10)
                            .transition(.scale(scale: 2.6).combined(with: .opacity))
                    }
                }
                .font(.system(size: i == 1 ? size * 1.2 : size, weight: .bold))
                .offset(y: i == 1 ? -6 : 0)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(count)/3")
        .task {
            guard !reduceMotion else { landed = count; return }
            try? await Task.sleep(for: .milliseconds(350))
            for k in 0..<count {
                withAnimation(Motion.pop) { landed = k + 1 }
                Haptics.shared.play(.medium)
                SoundEngine.shared.play(.balls(0.5 + 0.2 * Double(k)))
                try? await Task.sleep(for: .milliseconds(260))
            }
        }
    }
}

/// Slow rays of gold light behind a winner.
struct Rays: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
            let turn = timeline.date.timeIntervalSinceReferenceDate * 0.25
            Canvas { c, size in
                let centre = CGPoint(x: size.width / 2, y: size.height / 2), r = min(size.width, size.height) / 2
                let gold = GraphicsContext.Shading.radialGradient(Gradient(colors: [Palette.amber.opacity(0.55), Palette.orange.opacity(0)]), center: centre, startRadius: r * 0.15, endRadius: r)
                for k in 0..<12 {
                    let a = turn + Double(k) * .pi / 6, w = 0.11
                    c.fill(Path { p in
                        p.move(to: centre)
                        p.addLine(to: CGPoint(x: centre.x + cos(a - w) * r, y: centre.y + sin(a - w) * r))
                        p.addLine(to: CGPoint(x: centre.x + cos(a + w) * r, y: centre.y + sin(a + w) * r))
                        p.closeSubpath()
                    }, with: gold)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Cells grow into place as the list scrolls.
    func rise() -> some View { modifier(Rise()) }
}

private struct Rise: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let still = reduceMotion
        content.scrollTransition(.animated(Motion.surface).threshold(.visible(0.12))) { view, phase in
            view.opacity(phase.isIdentity ? 1 : 0.2)
                .scaleEffect(phase.isIdentity || still ? 1 : 0.90)
                .offset(y: phase.isIdentity || still ? 0 : phase.value * 24)
        }
    }
}
