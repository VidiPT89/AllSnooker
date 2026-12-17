import SwiftUI

/// A small living table for the home cards. It plays shots on the real physics, one after the other.
struct MiniTable: View {
    let mode: GameMode
    let cloth: ClothItem
    let balls: BallSetItem
    var active = true
    @State private var film: MiniFilm
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(mode: GameMode, cloth: ClothItem, balls: BallSetItem, active: Bool = true) {
        self.mode = mode
        self.cloth = cloth
        self.balls = balls
        self.active = active
        _film = State(initialValue: MiniFilm(mode))
    }

    var body: some View {
        let spec = film.spec
        let long = spec.length + 2 * TableGeometry.border, wide = spec.width + 2 * TableGeometry.border
        GeometryReader { geometry in
            let unit = geometry.size.width / long
            ZStack {
                Image(uiImage: MiniArt.table(spec.kind, cloth))
                    .resizable()
                    .interpolation(.high)
                TimelineView(.animation(minimumInterval: 1 / 60, paused: !active || reduceMotion)) { timeline in
                    Canvas { context, size in
                        film.advance(to: timeline.date, running: active && !reduceMotion)
                        let r = spec.ballRadius * unit * 1.15
                        for (id, p) in film.positions {
                            let q = CGPoint(x: size.width / 2 + p.x * unit, y: size.height / 2 - p.y * unit)
                            context.fill(Path(ellipseIn: CGRect(x: q.x - r, y: q.y - r * 0.7, width: 2.1 * r, height: 2.1 * r)), with: .color(.black.opacity(0.35)))
                            BallPainter.draw(BallLook.of(id, mode: mode, set: balls, colourBlind: false),
                                             in: CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r), context: context)
                        }
                    }
                }
            }
        }
        .aspectRatio(long / wide, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// Small pictures of tables, made once.
@MainActor
enum MiniArt {
    private static var cache: [String: UIImage] = [:]

    static func table(_ kind: TableKind, _ cloth: ClothItem) -> UIImage {
        let key = "\(kind.rawValue)-\(cloth.rawValue)"
        if let image = cache[key] { return image }
        let spec = TableSpec.of(kind)
        let image = TableArt.image(kind, cloth: cloth.rgb, scale: 900 / CGFloat(spec.length + 2 * TableGeometry.border))
        cache[key] = image
        return image
    }
}

@MainActor
private final class MiniFilm {
    private var game: Game
    private var world: World
    private var last: Date?
    private var rest = 1.0
    private var rng = SeededRandom(seed: 99)
    private var left = 0.0
    private var shots = 0
    let spec: TableSpec

    init(_ mode: GameMode) {
        var c = MatchConfig()
        c.mode = mode
        c.seed = 5
        c.reds = 15
        game = Game(c, firstPlayer: 0)
        world = game.world()
        world.recordsEvents = false
        spec = game.spec
    }

    var positions: [(Int, Vec)] { world.balls.filter { $0.state == .table }.map { ($0.id, $0.pos) } }

    func advance(to date: Date, running: Bool) {
        guard running else { last = nil; return }
        let dt = last.map { min(0.05, max(0, date.timeIntervalSince($0))) } ?? 0
        last = date
        if world.isMoving {
            left += dt
            while left > World.dt { world.step(); left -= World.dt }
            return
        }
        rest -= dt
        guard rest <= 0 else { return }
        rest = 0.9
        shots += 1
        let onTable = world.balls.filter { $0.state == .table }
        let others = onTable.filter { $0.id != 0 }
        if shots > 9 || others.count < 3 || !world.isOnTable(0) {
            shots = 0
            world = game.world()
            world.recordsEvents = false
            return
        }
        let cue = world.ball(0)!.pos
        if shots == 1 {
            let nearest = others.min { $0.pos.x < $1.pos.x }!
            let goal = game.config.mode == .snooker ? Vec(spec.halfLength * 0.55, -0.02) : nearest.pos
            world.strike(0, Stroke(angle: (goal - cue).angle, speed: game.config.mode == .carom ? 3 : 8))
            return
        }
        let lines = ShotFinder.direct(world, cue: cue, targets: others.map(\.id)).sorted { $0.cut < $1.cut }
        if let line = lines.first {
            world.strike(0, Stroke(angle: line.angle, speed: 2.2, up: rng.range(-0.3, 0.3)))
        } else {
            let target = others[rng.int(others.count)]
            world.strike(0, Stroke(angle: (target.pos - cue).angle + rng.range(-0.02, 0.02), speed: 3))
        }
    }
}
