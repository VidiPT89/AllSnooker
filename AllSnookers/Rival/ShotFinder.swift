import Foundation

/// A way to pot a ball, before any simulation.
struct PotLine: Equatable {
    let target: Int
    let pocket: Int
    let ghost: Vec
    let angle: Double
    /// Angle between the cue ball's path and the target's path.
    let cut: Double
    let cueDistance: Double
    let targetDistance: Double
    var banked = false
}

enum ShotFinder {
    /// Every straight pot that nothing blocks.
    static func direct(_ world: World, cue: Vec, cueID: Int = 0, targets: [Int]) -> [PotLine] {
        var lines: [PotLine] = []
        let r = world.radius
        for id in targets {
            guard let t = world.ball(id), t.state == .table else { continue }
            for hole in world.geometry.pockets {
                let way = hole.mouth - t.pos
                let d = way.unit
                if hole.isMiddle && d.dot(hole.outward) < 0.5 { continue }
                let ghost = t.pos - d * (2 * r)
                let path = ghost - cue
                guard path.length > 0.002 else { continue }
                let cut = acos(max(-1, min(1, path.unit.dot(d))))
                if cut > Angle.degrees(76) { continue }
                if abs(ghost.x) > world.spec.halfLength - r * 0.98 || abs(ghost.y) > world.spec.halfWidth - r * 0.98 { continue }
                if !world.isClear(from: t.pos, to: hole.mouth, ignoring: [cueID, id]) { continue }
                if !world.isClear(from: cue, to: ghost, ignoring: [cueID, id]) { continue }
                lines.append(PotLine(target: id, pocket: hole.index, ghost: ghost, angle: path.angle, cut: cut,
                                     cueDistance: path.length, targetDistance: way.length))
            }
        }
        return lines
    }

    /// Pots off one cushion. The angle is the mirror one, so it still has to be tuned by simulation.
    static func banks(_ world: World, cue: Vec, targets: [Int]) -> [PotLine] {
        var lines: [PotLine] = []
        let r = world.radius
        let ex = world.spec.halfLength - r, ey = world.spec.halfWidth - r
        for id in targets {
            guard let t = world.ball(id), t.state == .table else { continue }
            for hole in world.geometry.pockets {
                let images = [(Vec(2 * ex - hole.mouth.x, hole.mouth.y), true), (Vec(-2 * ex - hole.mouth.x, hole.mouth.y), true),
                              (Vec(hole.mouth.x, 2 * ey - hole.mouth.y), false), (Vec(hole.mouth.x, -2 * ey - hole.mouth.y), false)]
                for (image, isEnd) in images {
                    let d = (image - t.pos).unit
                    let limit = isEnd ? (d.x > 0 ? ex : -ex) : (d.y > 0 ? ey : -ey)
                    let travel = isEnd ? (limit - t.pos.x) / d.x : (limit - t.pos.y) / d.y
                    guard travel.isFinite, travel > 0.08 else { continue }
                    let touch = t.pos + d * travel
                    guard abs(touch.x) <= ex + 0.001, abs(touch.y) <= ey + 0.001 else { continue }
                    if hole.mouth.distance(to: touch) < 0.25 { continue }
                    let ghost = t.pos - d * (2 * r)
                    let path = ghost - cue
                    guard path.length > 0.002 else { continue }
                    let cut = acos(max(-1, min(1, path.unit.dot(d))))
                    if cut > Angle.degrees(52) { continue }
                    if !world.isClear(from: t.pos, to: touch, ignoring: [0, id]) { continue }
                    if !world.isClear(from: touch, to: hole.mouth, ignoring: [0, id]) { continue }
                    if !world.isClear(from: cue, to: ghost, ignoring: [0, id]) { continue }
                    lines.append(PotLine(target: id, pocket: hole.index, ghost: ghost, angle: path.angle, cut: cut,
                                         cueDistance: path.length, targetDistance: travel + hole.mouth.distance(to: touch), banked: true))
                }
            }
        }
        return lines
    }

    /// Ways to reach a hidden ball off one cushion, by mirroring it.
    static func kicks(_ world: World, cue: Vec, targets: [Int]) -> [Double] {
        let r = world.radius
        let ex = world.spec.halfLength - r, ey = world.spec.halfWidth - r
        var angles: [Double] = []
        for id in targets {
            guard let t = world.ball(id)?.pos else { continue }
            for image in [Vec(2 * ex - t.x, t.y), Vec(-2 * ex - t.x, t.y), Vec(t.x, 2 * ey - t.y), Vec(t.x, -2 * ey - t.y)] {
                angles.append((image - cue).angle)
            }
        }
        return angles
    }

    /// Chance of a pot for a hand whose aim has a normal error of `sigma` radians.
    static func chance(_ line: PotLine, in world: World, sigma: Double) -> Double {
        let spec = world.spec
        let r = spec.ballRadius
        let hole = world.geometry.pockets[line.pocket]
        let mouth = hole.isMiddle ? spec.middleMouth : spec.cornerMouth
        var room = mouth / 2 - r * 0.82
        if hole.isMiddle {
            let d = (hole.mouth - (line.ghost + (hole.mouth - line.ghost).unit * 2 * r)).unit
            room *= max(0.15, d.dot(hole.outward))
        }
        let spread = sigma * max(0.12, line.cueDistance) / (2 * r * max(0.16, cos(line.cut)))
        let deviation = max(1e-6, (spread * spread + 0.004 * 0.004).squareRoot())
        let tolerance = atan(max(0.004, room) / max(0.05, line.targetDistance))
        var p = erf(tolerance / (deviation * 2.0.squareRoot()))
        if line.banked { p *= 0.6 }
        return max(0, min(0.99, p))
    }

    /// The best straight pot from a position: how good it is to play from there.
    static func bestChance(_ world: World, cue: Vec, targets: [Int], sigma: Double) -> Double {
        direct(world, cue: cue, targets: targets).map { chance($0, in: world, sigma: sigma) }.max() ?? 0
    }

    private static let nudges: [Double] = [0, 0.12, -0.12, 0.3, -0.3, 0.6, -0.6].map(Angle.degrees)
    private static let bankNudges: [Double] = [0, 0.4, -0.4, 0.9, -0.9, 1.5, -1.5, 2.2, -2.2, 3, -3].map(Angle.degrees)

    /// Corrects the aim until the ball drops. Returns the stroke and the table it leaves.
    static func tune(_ world: World, cue: Int = 0, line: PotLine, speed: Double, up: Double, across: Double) -> (Stroke, World)? {
        for nudge in line.banked ? bankNudges : nudges {
            let stroke = Stroke(angle: line.angle + nudge, speed: speed, up: up, across: across)
            var w = world
            w.strike(cue, stroke)
            w.settle()
            let dropped = w.events.contains {
                if case .pocket(line.target, line.pocket, _) = $0.event { return true }
                return false
            }
            if dropped { return (stroke, w) }
        }
        return nil
    }
}
