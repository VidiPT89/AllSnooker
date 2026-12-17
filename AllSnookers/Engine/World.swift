import Foundation

enum ClothSpeed: String, Codable, CaseIterable {
    case slow, normal, fast

    var rolling: Double {
        switch self {
        case .slow: return 0.0120
        case .normal: return 0.0085
        case .fast: return 0.0062
        }
    }
}

struct Ball: Equatable {
    enum State: Equatable { case table, potted, off }

    let id: Int
    var pos: Vec
    var vel = Vec.zero
    /// Roll, as the spin around the x and y axes.
    var roll = Vec.zero
    /// Side spin, around the vertical axis.
    var side = 0.0
    var state = State.table
    var moving = false
    /// Time left in the air after an overhit break.
    var air = 0.0

    init(id: Int, pos: Vec) {
        self.id = id
        self.pos = pos
    }
}

/// What the cue does. `up` and `across` are the contact point in ball radii, from the centre.
struct Stroke: Codable, Equatable {
    var angle: Double
    var speed: Double
    var up = 0.0
    var across = 0.0

    /// Further out than this, the tip slips off the ball.
    static let safeOffset = 0.52
    static let maxOffset = 0.62
    var offset: Double { (up * up + across * across).squareRoot() }
    var isMiscue: Bool { offset > Stroke.safeOffset }
}

enum TableEvent: Equatable {
    case balls(Int, Int, speed: Double, at: Vec)
    case cushion(Int, speed: Double, at: Vec, jaw: Bool)
    case pocket(Int, pocket: Int, speed: Double)
    case off(Int)
}

struct TimedEvent: Equatable {
    let time: Double
    let event: TableEvent
}

/// The balls on a table and the physics that moves them: a fixed step of 1/120 s,
/// with the exact moment of every contact solved inside the step. No randomness.
struct World {
    static let dt = 1.0 / 120.0
    private static let g = 9.81
    private static let slideFriction = 0.21
    private static let spinDecay = 11.0
    private static let ballBounce = 0.98
    private static let ballGrip = 0.055
    private static let cushionGrip = 0.20
    private static let restSpeed = 0.006
    /// A break faster than this, off the centre of the rack, lifts the cue ball.
    static let jumpSpeed = 11.0

    let geometry: TableGeometry
    var balls: [Ball]
    var rollingFriction: Double
    private(set) var time = 0.0
    var events: [TimedEvent] = []
    var recordsEvents = true

    var spec: TableSpec { geometry.spec }
    var radius: Double { geometry.spec.ballRadius }

    init(table: TableKind, balls: [Ball], cloth: ClothSpeed = .normal) {
        geometry = .of(table)
        self.balls = balls
        rollingFriction = cloth.rolling
    }

    var isMoving: Bool { balls.contains { $0.moving } }

    func index(of id: Int) -> Int? { balls.firstIndex { $0.id == id } }
    func ball(_ id: Int) -> Ball? { balls.first { $0.id == id } }
    func isOnTable(_ id: Int) -> Bool { ball(id)?.state == .table }

    // MARK: Strike

    mutating func strike(_ id: Int, _ stroke: Stroke) {
        guard let i = index(of: id), balls[i].state == .table else { return }
        time = 0
        events.removeAll(keepingCapacity: true)
        var angle = stroke.angle
        var speed = stroke.speed
        var up = stroke.up, across = stroke.across
        if stroke.isMiscue {
            // The tip slips: a weak shot that leaves to the other side, without the spin.
            angle += across * 0.35
            speed *= 0.35
            up *= 0.2
            across *= 0.2
        }
        let d = Vec(angle: angle)
        let r = radius
        balls[i].vel = d * speed
        balls[i].roll = Vec(-d.y, d.x) * (2.5 * speed * up / r)
        // Hitting the right side of the ball turns it anticlockwise seen from above.
        balls[i].side = 2.5 * speed * across / r
        balls[i].moving = speed > 0
    }

    // MARK: Step

    mutating func step() {
        let dt = World.dt
        for i in balls.indices where balls[i].moving { applyCloth(i, dt) }
        resolveContacts(dt)
        separate()
        time += dt
    }

    /// Runs until every ball rests. Returns the time it took.
    @discardableResult
    mutating func settle(limit: Double = 25) -> Double {
        while isMoving && time < limit { step() }
        if time >= limit {
            for i in balls.indices { stop(i) }
        }
        return time
    }

    private mutating func stop(_ i: Int) {
        balls[i].vel = .zero
        balls[i].roll = .zero
        balls[i].side = 0
        balls[i].moving = false
        balls[i].air = 0
    }

    private mutating func applyCloth(_ i: Int, _ dt: Double) {
        var b = balls[i]
        if b.air > 0 {
            b.air = max(0, b.air - dt)
            balls[i] = b
            return
        }
        let r = radius
        // Speed of the point that touches the cloth: zero when the ball rolls.
        let slip = Vec(b.vel.x - r * b.roll.y, b.vel.y + r * b.roll.x)
        let s = slip.length
        let push = World.slideFriction * World.g * dt
        if s > 3.5 * push {
            let u = slip / s
            b.vel -= u * push
            let k = 2.5 * push / r
            b.roll += Vec(-u.y, u.x) * k
        } else {
            // What is left of the slide, then pure rolling.
            b.vel -= slip / 3.5
            let v = b.vel.length
            let slow = rollingFriction * World.g * dt
            if v <= max(slow, World.restSpeed) {
                balls[i] = b
                stop(i)
                return
            }
            b.vel = b.vel * ((v - slow) / v)
            b.roll = Vec(-b.vel.y, b.vel.x) / r
        }
        let decay = World.spinDecay * dt
        b.side = abs(b.side) <= decay ? 0 : b.side - decay * (b.side > 0 ? 1 : -1)
        balls[i] = b
    }

    private enum Contact {
        case balls(Int, Int)
        case wall(Int, Int)
        case corner(Int, Int)
        case pocket(Int, Int)
        case escaped(Int)
    }

    private mutating func resolveContacts(_ dt: Double) {
        let geometry = self.geometry
        let r = radius
        let reach = 4 * r * r
        let nearX = geometry.spec.halfLength - 0.11, nearY = geometry.spec.halfWidth - 0.11
        let outX = geometry.spec.halfLength + 0.16, outY = geometry.spec.halfWidth + 0.16
        var left = dt
        var rounds = 0
        let count = balls.count

        while left > 1e-10 && rounds < 400 {
            rounds += 1
            var best = left
            var contact: Contact?

            balls.withUnsafeBufferPointer { b in
                for i in 0..<count where b[i].moving && b[i].state == .table {
                    let p = b[i].pos, v = b[i].vel
                    if b[i].air <= 0 {
                        for j in 0..<count where j != i && b[j].state == .table && b[j].air <= 0 {
                            if b[j].moving && j < i { continue }
                            let dpx = b[j].pos.x - p.x, dpy = b[j].pos.y - p.y
                            let dvx = b[j].vel.x - v.x, dvy = b[j].vel.y - v.y
                            let k = dpx * dvx + dpy * dvy
                            if k >= -1e-9 { continue }
                            let c = dpx * dpx + dpy * dpy - reach
                            if c <= 1e-12 {
                                // Already touching: only a real approach counts.
                                if -k > 2 * r * 0.0006 { best = 0; contact = .balls(i, j) }
                                continue
                            }
                            let a = dvx * dvx + dvy * dvy
                            let disc = k * k - a * c
                            if disc < 0 { continue }
                            let t = (-k - disc.squareRoot()) / a
                            if t < best { best = max(0, t); contact = .balls(i, j) }
                        }
                    }
                    let ex = p.x + v.x * best, ey = p.y + v.y * best
                    if max(abs(p.x), abs(ex)) < nearX && max(abs(p.y), abs(ey)) < nearY { continue }

                    for (w, wall) in geometry.walls.enumerated() {
                        let vn = v.dot(wall.normal)
                        if vn >= -1e-9 { continue }
                        let gap = (p - wall.a).dot(wall.normal) - r
                        if gap < -r { continue }
                        let t = max(0, gap / -vn)
                        if t >= best { continue }
                        let s = (p + v * t - wall.a).dot(wall.direction)
                        if s < 0 || s > wall.length { continue }
                        best = t
                        contact = .wall(i, w)
                    }
                    for (c, corner) in geometry.corners.enumerated() {
                        let d = corner.centre - p
                        let k = -d.dot(v)
                        if k >= -1e-9 { continue }
                        let rr = r + corner.radius
                        let cc = d.lengthSquared - rr * rr
                        if cc <= 1e-12 { best = 0; contact = .corner(i, c); continue }
                        let a = v.lengthSquared
                        let disc = k * k - a * cc
                        if disc < 0 { continue }
                        let t = (-k - disc.squareRoot()) / a
                        if t < best { best = max(0, t); contact = .corner(i, c) }
                    }
                    for (h, hole) in geometry.pockets.enumerated() {
                        let d = hole.centre - p
                        let cc = d.lengthSquared - hole.radius * hole.radius
                        if cc <= 0 { best = 0; contact = .pocket(i, h); continue }
                        let k = -d.dot(v)
                        if k >= 0 { continue }
                        let a = v.lengthSquared
                        let disc = k * k - a * cc
                        if disc < 0 { continue }
                        let t = (-k - disc.squareRoot()) / a
                        if t < best { best = max(0, t); contact = .pocket(i, h) }
                    }
                    if abs(p.x) > outX || abs(p.y) > outY { best = 0; contact = .escaped(i) }
                }
            }

            for i in 0..<count where balls[i].moving && balls[i].state == .table {
                balls[i].pos += balls[i].vel * best
            }
            left -= best
            guard let hit = contact else { break }
            let at = time + dt - left
            switch hit {
            case .balls(let i, let j): bounce(i, j, at)
            case .wall(let i, let w):
                let wall = geometry.walls[w]
                cushion(i, normal: wall.normal, jaw: wall.isJaw, at)
            case .corner(let i, let c):
                cushion(i, normal: (balls[i].pos - geometry.corners[c].centre).unit, jaw: true, at)
            case .pocket(let i, let h):
                let speed = balls[i].vel.length
                stop(i)
                balls[i].state = .potted
                note(.pocket(balls[i].id, pocket: h, speed: speed), at)
            case .escaped(let i):
                stop(i)
                balls[i].state = .off
                note(.off(balls[i].id), at)
            }
        }
    }

    private mutating func note(_ event: TableEvent, _ at: Double) {
        if recordsEvents { events.append(TimedEvent(time: at, event: event)) }
    }

    private mutating func bounce(_ i: Int, _ j: Int, _ at: Double) {
        let r = radius
        let n = (balls[j].pos - balls[i].pos).unit
        let t = n.perp
        let rel = balls[i].vel - balls[j].vel
        let vn = rel.dot(n)
        guard vn > 0 else { return }
        let e = vn < 0.02 ? 0.5 : World.ballBounce
        let jn = (1 + e) / 2 * vn
        let slip = rel.dot(t) + r * (balls[i].side + balls[j].side)
        let limit = World.ballGrip * jn
        let jt = max(-limit, min(limit, slip / 7))

        balls[i].vel -= n * jn + t * jt
        balls[j].vel += n * jn + t * jt
        balls[i].side -= 2.5 * jt / r
        balls[j].side -= 2.5 * jt / r
        balls[i].moving = true
        balls[j].moving = true
        if vn > World.jumpSpeed * 0.86 && rel.length > World.jumpSpeed && abs(rel.dot(t)) > 0.28 * rel.length {
            balls[i].air = 0.6
        }
        note(.balls(balls[i].id, balls[j].id, speed: vn, at: (balls[i].pos + balls[j].pos) / 2), at)
    }

    private mutating func cushion(_ i: Int, normal n: Vec, jaw: Bool, _ at: Double) {
        let r = radius
        var b = balls[i]
        let vn = -b.vel.dot(n)
        guard vn > 0 else { return }
        if b.air > 0 {
            let id = b.id
            stop(i)
            balls[i].state = .off
            note(.off(id), at)
            return
        }
        // Faster balls sink deeper in the rubber and give less back.
        let e = jaw ? 0.62 : max(0.66, 0.90 - 0.026 * vn)
        let jn = (1 + e) * vn
        let t = n.perp
        let slip = b.vel.dot(t) - b.side * r
        let limit = World.cushionGrip * jn
        let jt = max(-limit, min(limit, -slip / 3.5))
        b.vel += n * jn + t * jt
        b.side -= 2.5 * jt / r
        // The rubber grips the roll that went into it.
        let axis = n.perp
        let into = b.roll.dot(axis)
        b.roll -= axis * (into * 0.92)
        balls[i] = b
        note(.cushion(b.id, speed: vn, at: b.pos - n * r, jaw: jaw), at)
    }

    /// Undoes the tiny overlaps that rounding leaves in tight clusters.
    private mutating func separate() {
        let d = 2 * radius
        let count = balls.count
        for i in 0..<count where balls[i].state == .table && balls[i].air <= 0 {
            for j in 0..<count where j != i && (balls[i].moving || balls[j].moving) {
                if j < i || balls[j].state != .table || balls[j].air > 0 { continue }
                let dp = balls[j].pos - balls[i].pos
                let l2 = dp.lengthSquared
                if l2 >= d * d - 1e-10 { continue }
                let l = l2.squareRoot()
                let n = l > 1e-9 ? dp / l : Vec(1, 0)
                let push = (d - l) / 2 + 1e-9
                balls[i].pos -= n * push
                balls[j].pos += n * push
            }
        }
    }

    /// Kinetic energy per unit of mass, spin included.
    var energy: Double {
        balls.filter { $0.state == .table }.reduce(0) { sum, b in
            let spin = b.roll.lengthSquared + b.side * b.side
            return sum + 0.5 * b.vel.lengthSquared + 0.2 * radius * radius * spin
        }
    }

    // MARK: Free space

    /// Whether a ball of this table fits at `p` without touching another one.
    func isFree(_ p: Vec, ignoring ids: Set<Int> = []) -> Bool {
        let r = radius
        guard abs(p.x) <= spec.halfLength - r, abs(p.y) <= spec.halfWidth - r else { return false }
        for hole in geometry.pockets where p.distance(to: hole.centre) < hole.radius + 0.004 { return false }
        for corner in geometry.corners where p.distance(to: corner.centre) < r + corner.radius { return false }
        return !balls.contains { $0.state == .table && !ids.contains($0.id) && $0.pos.distance(to: p) < 2 * r + 0.0004 }
    }

    /// Whether a ball can travel straight from `a` to `b` without touching the others.
    func isClear(from a: Vec, to b: Vec, ignoring ids: Set<Int>, margin: Double = 0) -> Bool {
        let need = 2 * radius + margin
        return !balls.contains {
            $0.state == .table && !ids.contains($0.id) && $0.pos.distance(toSegment: a, b) < need
        }
    }
}
