import Foundation

enum Lesson: String, Codable, CaseIterable, Identifiable {
    case aim, thin, follow, draw, side, bank, position, safety
    var id: String { rawValue }
    static let attempts = 5

    static func stars(_ successes: Int) -> Int {
        switch successes {
        case 5...: return 3
        case 3...4: return 2
        case 1...2: return 1
        default: return 0
        }
    }
}

enum DrillVerdict: String, Codable, CaseIterable {
    case success, noContact, missed, cuePotted, short, long, aside, noCushion, stillVisible, wrongBall
}

/// One attempt of a lesson: the balls, and the zone where the cue ball has to stop, if any.
struct Drill: Equatable {
    struct Zone: Equatable {
        var centre: Vec
        var radius: Double
    }

    static let table = TableKind.international
    static let target = 1

    let lesson: Lesson
    let attempt: Int
    var balls: [Game.Spot]
    var zone: Zone?
    /// A stroke that passes, found on the same physics. The zone is drawn around it.
    var reference: Stroke?

    func world() -> World {
        World(table: Drill.table, balls: balls.map { Ball(id: $0.id, pos: $0.pos) })
    }

    static func make(_ lesson: Lesson, attempt: Int) -> Drill {
        let k = Double(attempt)
        let flip = attempt % 2 == 0 ? 1.0 : -1.0
        let geometry = TableGeometry.of(table)
        let r = TableSpec.of(table).ballRadius

        /// A pot into the far corner on the `flip` side, with the cue ball at `distance` and a cut angle.
        func pot(_ target: Vec, distance: Double, cut: Double) -> [Game.Spot] {
            let hole = geometry.pockets[flip > 0 ? 2 : 3]
            let d = (hole.mouth - target).unit
            let ghost = target - d * (2 * r)
            let cue = ghost + Vec(angle: (-d).angle + Angle.degrees(cut), length: distance)
            return [Game.Spot(id: 0, pos: cue), Game.Spot(id: Drill.target, pos: target)]
        }

        func withZone(_ drill: Drill, speed: Double, up: Double, across: Double, radius: Double) -> Drill {
            var out = drill
            let w = drill.world()
            let lines = ShotFinder.direct(w, cue: drill.balls[0].pos, targets: [Drill.target])
                .sorted { $0.cut < $1.cut }
            for line in lines {
                for pace in [speed, speed * 1.15, speed * 0.87] {
                    if let (stroke, after) = ShotFinder.tune(w, line: line, speed: pace, up: up, across: across),
                       let cue = after.ball(0), cue.state == .table {
                        out.zone = Zone(centre: cue.pos, radius: radius)
                        out.reference = stroke
                        return out
                    }
                }
            }
            return out
        }

        switch lesson {
        case .aim:
            return Drill(lesson: lesson, attempt: attempt,
                         balls: pot(Vec(0.78 - 0.07 * k, flip * (0.22 - 0.03 * k)), distance: 0.35 + 0.05 * k, cut: 3 * k * flip))
        case .thin:
            return Drill(lesson: lesson, attempt: attempt,
                         balls: pot(Vec(0.82 - 0.05 * k, flip * (0.25 - 0.02 * k)), distance: 0.42, cut: flip * -(42 + 4 * k)))
        case .follow:
            let d = Drill(lesson: lesson, attempt: attempt,
                          balls: pot(Vec(0.50 - 0.05 * k, flip * 0.10), distance: 0.32 + 0.03 * k, cut: flip * 4))
            return withZone(d, speed: 1.7, up: 0.42, across: 0, radius: 0.15)
        case .draw:
            let d = Drill(lesson: lesson, attempt: attempt,
                          balls: pot(Vec(0.60 - 0.05 * k, flip * 0.12), distance: 0.34 + 0.02 * k, cut: flip * 3))
            return withZone(d, speed: 2.5, up: -0.45, across: 0, radius: 0.16)
        case .side:
            let d = Drill(lesson: lesson, attempt: attempt,
                          balls: pot(Vec(0.92 - 0.03 * k, flip * (0.32 - 0.02 * k)), distance: 0.40, cut: flip * -(30 + 2 * k)))
            return withZone(d, speed: 2.9, up: 0.05, across: flip * 0.45, radius: 0.17)
        case .bank:
            let x = 0.16 + 0.05 * k
            return Drill(lesson: lesson, attempt: attempt, balls: [
                Game.Spot(id: 0, pos: Vec(x + 0.26, flip * -0.22)),
                Game.Spot(id: Drill.target, pos: Vec(x, flip * 0.18)),
            ])
        case .position:
            var d = Drill(lesson: lesson, attempt: attempt,
                          balls: pot(Vec(0.72 - 0.06 * k, flip * 0.16), distance: 0.40, cut: flip * -(22 + 3 * k)))
            d.balls.append(Game.Spot(id: 2, pos: Vec(-0.55, flip * -0.30)))
            return withZone(d, speed: 2.1, up: 0.2, across: 0, radius: 0.20)
        case .safety:
            return Drill(lesson: lesson, attempt: attempt, balls: [
                Game.Spot(id: 0, pos: Vec(-0.35 - 0.05 * k, flip * 0.12)),
                Game.Spot(id: Drill.target, pos: Vec(0.15 + 0.03 * k, flip * 0.06)),
                Game.Spot(id: 8, pos: Vec(0.36 + 0.03 * k, flip * -0.16)),
                Game.Spot(id: 14, pos: Vec(-0.10, flip * -0.30)),
            ])
        }
    }

    func judge(_ o: ShotOutcome, final: World) -> DrillVerdict {
        if o.cuePotted || o.off.contains(0) { return .cuePotted }
        guard let first = o.firstContact else { return .noContact }
        if first != Drill.target { return .wrongBall }
        let dropped = o.pocket(of: Drill.target) != nil
        if lesson == .safety {
            if dropped { return .missed }
            let spots = final.balls.filter { $0.state == .table }.map { Game.Spot(id: $0.id, pos: $0.pos) }
            return Sight.isSnookered(spots, cue: 0, on: [Drill.target], table: Drill.table) ? .success : .stillVisible
        }
        guard dropped else { return .missed }
        if lesson == .bank { return (o.bankCount[Drill.target] ?? 0) >= 1 ? .success : .noCushion }
        if let zone, let cue = final.ball(0) {
            let rest = cue.pos
            if rest.distance(to: zone.centre) <= zone.radius { return .success }
            let contact = world().ball(Drill.target)!.pos
            let way = zone.centre - contact
            let along = (rest - contact).dot(way.unit)
            let aside = abs((rest - contact).cross(way.unit))
            if aside > zone.radius && aside > abs(along - way.length) { return .aside }
            return along < way.length ? .short : .long
        }
        return .success
    }

    /// A stroke that passes this drill, for "Show me": the reference, or the first one a sweep finds.
    static func solution(_ drill: Drill) -> Stroke? {
        func passes(_ stroke: Stroke) -> Bool {
            var w = drill.world()
            w.strike(0, stroke)
            w.settle()
            return drill.judge(ShotOutcome(cue: 0, events: w.events, final: w), final: w) == .success
        }
        if let reference = drill.reference, passes(reference) { return reference }
        let w = drill.world()
        let cue = drill.balls[0].pos
        let lines = drill.lesson == .bank ? ShotFinder.banks(w, cue: cue, targets: [target]) : ShotFinder.direct(w, cue: cue, targets: [target])
        if drill.lesson != .safety {
            for line in lines.sorted(by: { $0.cut < $1.cut }) {
                for speed in [1.6, 2.2, 3.0] {
                    if let (stroke, _) = ShotFinder.tune(w, line: line, speed: speed, up: 0, across: 0), passes(stroke) { return stroke }
                }
            }
        }
        let to = w.ball(target)!.pos - cue
        let half = asin(min(1, 2 * w.radius / to.length))
        for speed in stride(from: 0.7, through: 3.4, by: 0.3) {
            for k in -24...24 {
                let stroke = Stroke(angle: to.angle + half * Double(k) / 25, speed: speed)
                if passes(stroke) { return stroke }
            }
        }
        return nil
    }
}
