import Foundation

struct Pot: Codable, Equatable {
    let ball: Int
    let pocket: Int
}

/// What happened in a shot, read from the events of the world. This is all the rules look at.
struct ShotOutcome: Equatable {
    var firstContact: Int?
    /// Balls the cue ball touched, in order, each one once.
    var touched: [Int] = []
    var potted: [Pot] = []
    var off: [Int] = []
    /// Cushions the cue ball met before its second different ball.
    var cushionsBeforeSecond = 0
    /// How far up the table the cue ball went before it touched another one.
    var reach = -Double.infinity
    var railAfterContact = false
    /// Object balls that reached a cushion.
    var railed: Set<Int> = []
    /// Object balls that passed the middle of the table towards the breaker.
    var crossed: Set<Int> = []
    /// Cushions each object ball met before it dropped.
    var bankCount: [Int: Int] = [:]
    /// Whether the potted ball was sent in by another object ball.
    var combined: Set<Int> = []
    var cuePotted = false

    init(cue: Int, events: [TableEvent], final: World? = nil) {
        for event in events {
            switch event {
            case .balls(let a, let b, _, let at):
                if a == cue || b == cue {
                    if firstContact == nil { reach = max(reach, at.x) }
                    let other = a == cue ? b : a
                    if firstContact == nil { firstContact = other }
                    if !touched.contains(other) { touched.append(other) }
                } else {
                    combined.insert(a)
                    combined.insert(b)
                }
            case .cushion(let id, _, let at, let jaw):
                if firstContact != nil { railAfterContact = true }
                if id == cue {
                    if firstContact == nil { reach = max(reach, at.x) }
                    if touched.count < 2 && !jaw { cushionsBeforeSecond += 1 }
                } else {
                    railed.insert(id)
                    if !jaw { bankCount[id, default: 0] += 1 }
                    if at.x < 0 { crossed.insert(id) }
                }
            case .pocket(let id, let pocket, _):
                potted.append(Pot(ball: id, pocket: pocket))
                if id == cue { cuePotted = true }
            case .off(let id):
                off.append(id)
            }
        }
        if let final {
            for b in final.balls where b.id != cue && b.state == .table && b.pos.x < 0 { crossed.insert(b.id) }
        }
    }

    func pocket(of ball: Int) -> Int? { potted.first { $0.ball == ball }?.pocket }
}

/// The first stretch of a shot, for the aim line. Played on a copy of the world.
struct AimPreview: Equatable {
    var cuePath: [Vec] = []
    var ghost: Vec?
    var target: Int?
    var targetPath: [Vec] = []
    var cueAfter: [Vec] = []
    /// Where the target ball drops if it keeps its line.
    var pocket: Int?

    static func of(_ world: World, cue: Int, stroke: Stroke, reach: Double) -> AimPreview {
        var w = world
        var preview = AimPreview()
        var straight = stroke
        if straight.isMiscue {
            let k = Stroke.safeOffset / straight.offset
            straight.up *= k * 0.999
            straight.across *= k * 0.999
        }
        w.strike(cue, straight)
        guard let c = w.index(of: cue) else { return preview }
        preview.cuePath = [w.balls[c].pos]
        var seen = 0
        while w.isMoving && w.time < 6 {
            w.step()
            while seen < w.events.count {
                let e = w.events[seen]
                seen += 1
                switch e {
                case .cushion(let id, _, let at, _) where id == cue && preview.target == nil:
                    preview.cuePath.append(at)
                case .balls(let a, let b, _, let at) where (a == cue || b == cue) && preview.target == nil:
                    let other = a == cue ? b : a
                    preview.target = other
                    let start = world.ball(other)!.pos
                    preview.ghost = start + (at - start) * 2
                    preview.targetPath = [start]
                    preview.cueAfter = [preview.ghost!]
                default:
                    break
                }
            }
            if let target = preview.target, let t = w.index(of: target) {
                let start = preview.targetPath[0]
                let direction = w.balls[t].vel
                if preview.targetPath.count == 1 && direction.length > 0.01 {
                    let d = direction.unit
                    preview.pocket = pocketAhead(world, from: start, direction: d)
                    preview.targetPath.append(start + d * min(reach, room(world, from: start, direction: d, pocket: preview.pocket)))
                }
                preview.cueAfter.append(w.balls[c].pos)
                let travelled = preview.cueAfter.last!.distance(to: preview.cueAfter[0])
                if travelled > reach * 0.7 || w.balls[c].state != .table || !w.balls[c].moving { break }
            } else if w.balls[c].state != .table {
                break
            }
        }
        if preview.target == nil { preview.cuePath.append(w.balls[c].pos) } else { preview.cuePath.append(preview.ghost!) }
        return preview
    }

    /// How far a ball can go before a cushion or its pocket.
    private static func room(_ world: World, from p: Vec, direction d: Vec, pocket: Int?) -> Double {
        if let pocket { return (world.geometry.pockets[pocket].centre - p).dot(d) }
        let x = world.spec.halfLength - world.radius, y = world.spec.halfWidth - world.radius
        let across = abs(d.x) < 1e-9 ? .infinity : ((d.x > 0 ? x : -x) - p.x) / d.x
        let along = abs(d.y) < 1e-9 ? .infinity : ((d.y > 0 ? y : -y) - p.y) / d.y
        return max(0, min(across, along))
    }

    static func pocketAhead(_ world: World, from p: Vec, direction d: Vec) -> Int? {
        var best: (Int, Double)?
        for hole in world.geometry.pockets {
            let to = hole.mouth - p
            let along = to.dot(d)
            guard along > 0 else { continue }
            let aside = abs(to.cross(d))
            if aside < hole.radius * 0.95 && (best == nil || along < best!.1) { best = (hole.index, along) }
        }
        return best?.0
    }
}
