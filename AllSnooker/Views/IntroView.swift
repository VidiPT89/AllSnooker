import SwiftUI

/// The presentation: the lamp lights the cloth, the white breaks the rack and the name jumps in.
/// It leaves on its own after about two and a half seconds, or at a touch.
struct IntroView: View {
    /// Extra seconds on screen, only for the interface tests.
    var hold = 0.0
    let finish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var started = Date()
    @State private var titleIn = false
    @State private var creditsIn = false
    @State private var done = false
    @State private var film = IntroFilm()

    private static let hit = 0.75

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Palette.night
                if !reduceMotion {
                    TimelineView(.animation) { timeline in
                        let t = timeline.date.timeIntervalSince(started)
                        Canvas { context, size in draw(context, size, t) }
                    }
                } else {
                    RadialGradient(colors: [Color(hex: 0x14965A).opacity(0.6), .clear], center: .center, startRadius: 0, endRadius: geometry.size.height * 0.5)
                }

                ZStack {
                    let logo = min(270, geometry.size.width * 0.66, geometry.size.height * 0.46)
                    Rays().frame(width: logo * 2.3, height: logo * 2.3)
                    AppLogo(size: logo, shines: true)
                        .shadow(color: Palette.amber.opacity(0.45), radius: 34)
                        .accessibilityIdentifier("intro.title")
                }
                .scaleEffect(titleIn || reduceMotion ? 1 : 0.35)
                .opacity(titleIn ? 1 : 0)
                .position(x: geometry.size.width / 2, y: geometry.size.height * 0.40)

                VStack {
                    Spacer()
                    Credits(onDark: true)
                        .padding(.vertical, 14)
                        .padding(.horizontal, 22)
                        .background(Capsule().fill(.black.opacity(0.35)).blur(radius: 12))
                        .opacity(creditsIn ? 1 : 0)
                        .padding(.bottom, geometry.safeAreaInsets.bottom + 26)
                }
                .frame(maxWidth: .infinity)
            }
            .ignoresSafeArea()
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture { leave() }
        .statusBarHidden()
        .environment(\.colorScheme, .dark)
        .accessibilityAction { leave() }
        .task {
            started = Date()
            withAnimation(.easeOut(duration: 0.35)) { creditsIn = true }
            if reduceMotion {
                withAnimation(.easeInOut(duration: 0.5)) { titleIn = true }
            } else {
                try? await Task.sleep(for: .seconds(IntroView.hit))
                guard !done else { return }
                SoundEngine.shared.play(.strike(0.9))
                SoundEngine.shared.play(.balls(1))
                Haptics.shared.play(.heavy)
                withAnimation(.spring(response: 0.5, dampingFraction: 0.58)) { titleIn = true }
                for k in 0..<5 {
                    try? await Task.sleep(for: .milliseconds(70))
                    SoundEngine.shared.play(.balls(0.6 - Double(k) * 0.1))
                }
            }
            try? await Task.sleep(for: .seconds((reduceMotion ? 2.0 : 1.4) + hold))
            leave()
        }
    }

    private func leave() {
        guard !done else { return }
        done = true
        finish()
    }

    private func draw(_ context: GraphicsContext, _ size: CGSize, _ t: Double) {
        var c = context
        let lamp = min(1, max(0, (t - 0.05) / 0.5))
        // A lamp that flickers once before it stays on
        let flicker = t > 0.12 && t < 0.2 ? 0.35 : 1
        let centre = CGPoint(x: size.width / 2, y: size.height * 0.42)
        c.opacity = lamp * flicker
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
            Gradient(stops: [.init(color: RGB(0x1E9A5C).color, location: 0), .init(color: RGB(0x0C4A2E).color, location: 0.4), .init(color: Palette.night, location: 1)]),
            center: centre, startRadius: 0, endRadius: max(size.width, size.height) * 0.62))

        // The break runs up the screen, on the real physics.
        let unit = max(size.width / 1.15, size.height / 2.2)
        let balls = film.positions(at: t - IntroView.hit)
        let r = film.radius * unit
        for (id, p) in balls {
            var q = CGPoint(x: size.width / 2 - p.y * unit, y: size.height * 0.40 - (p.x - film.centre) * unit)
            if id == 0 && t < IntroView.hit {
                let k = t / IntroView.hit
                q.y += (1 - k) * size.height * 0.75
            }
            // The balls fade before they reach the credits.
            c.opacity = max(0, min(1, (size.height * 0.86 - q.y) / (size.height * 0.1)))
            if id == 0 && t < IntroView.hit { c.opacity = 1 }
            let shadow = CGRect(x: q.x - r * 1.05 + (q.x - centre.x) * 0.03, y: q.y - r * 0.85 + (q.y - centre.y) * 0.03, width: 2.2 * r, height: 2.2 * r)
            c.fill(Path(ellipseIn: shadow), with: .radialGradient(Gradient(colors: [.black.opacity(0.6), .clear]), center: CGPoint(x: shadow.midX, y: shadow.midY), startRadius: r * 0.5, endRadius: r * 1.15))
            BallPainter.draw(BallLook.of(id, mode: .eightBall, set: .classic, colourBlind: false),
                             in: CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r), context: c, turn: t * 6)
        }
    }
}

/// The break of the presentation, worked out once and played back by time.
private final class IntroFilm {
    private var frames: [[(Int, Vec)]] = []
    let radius: Double
    let centre: Double

    init() {
        var config = MatchConfig()
        config.seed = 21
        var game = Game(config, firstPlayer: 0)
        radius = game.spec.ballRadius
        centre = game.spec.footSpot.x
        let apex = game.spec.footSpot
        // The white starts next to the rack: its way there is drawn by the view.
        if let i = game.balls.firstIndex(where: { $0.id == 0 }) { game.balls[i].pos = apex - Vec(2 * radius + 0.004, -0.004) }
        var w = game.world()
        w.strike(0, Stroke(angle: -0.02, speed: 7.5))
        for _ in 0..<300 {
            frames.append(w.balls.filter { $0.state == .table }.map { ($0.id, $0.pos) })
            w.step()
        }
    }

    func positions(at t: Double) -> [(Int, Vec)] {
        frames[max(0, min(frames.count - 1, Int(t * 120)))]
    }
}
