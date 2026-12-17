import Foundation
#if canImport(SnookersCore)
@testable import SnookersCore
#else
@testable import AllSnookers
#endif

func world(_ table: TableKind = .international, _ balls: [(Int, Double, Double)]) -> World {
    World(table: table, balls: balls.map { Ball(id: $0.0, pos: Vec($0.1, $0.2)) })
}

/// A finished shot made by hand, to test the rules without the physics.
func outcome(_ events: [TableEvent], cue: Int = 0) -> ShotOutcome {
    ShotOutcome(cue: cue, events: events)
}

func hit(_ a: Int, _ b: Int) -> TableEvent { .balls(a, b, speed: 1, at: .zero) }
func rail(_ id: Int, x: Double = 0.5) -> TableEvent { .cushion(id, speed: 1, at: Vec(x, 0.6), jaw: false) }
func drop(_ id: Int, _ pocket: Int = 2) -> TableEvent { .pocket(id, pocket: pocket, speed: 1) }

extension World {
    /// Kinetic energy per unit of mass, spin included.
    var energy: Double {
        balls.filter { $0.state == .table }.reduce(0) { sum, b in
            let spin = b.roll.lengthSquared + b.side * b.side
            return sum + 0.5 * b.vel.lengthSquared + 0.2 * radius * radius * spin
        }
    }
}

extension Game {
    /// Plays a shot whose result is already known: the potted balls leave the table and the rest stay.
    @discardableResult
    mutating func scripted(_ events: [TableEvent], call: Int? = nil, pocket: Int? = nil, nominated: Int? = nil, push: Bool = false,
                           moving: [Int: Vec] = [:]) -> ShotReport {
        var w = world()
        for (id, p) in moving { if let i = w.index(of: id) { w.balls[i].pos = p } }
        for e in events {
            if case .pocket(let id, _, _) = e, let i = w.index(of: id) { w.balls[i].state = .potted }
            if case .off(let id) = e, let i = w.index(of: id) { w.balls[i].state = .off }
        }
        var shot = Shot(stroke: Stroke(angle: 0, speed: 1))
        shot.calledBall = call
        shot.calledPocket = pocket
        shot.nominated = nominated
        shot.isPush = push
        return play(shot, outcome: outcome(events, cue: cueBall), world: w)
    }

    mutating func keep(_ ids: [Int]) { balls.removeAll { !ids.contains($0.id) } }
}

func config(_ mode: GameMode, _ change: (inout MatchConfig) -> Void = { _ in }) -> MatchConfig {
    var c = MatchConfig()
    c.mode = mode
    c.seed = 42
    change(&c)
    return c
}
