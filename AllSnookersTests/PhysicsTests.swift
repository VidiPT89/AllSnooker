import XCTest
#if canImport(SnookersCore)
@testable import SnookersCore
#else
@testable import AllSnookers
#endif

final class PhysicsTests: XCTestCase {
    func testCollisionKeepsMomentumAndLosesALittleEnergy() {
        var w = world(.international, [(0, 0, 0), (1, 0.2, 0.02)])
        w.strike(0, Stroke(angle: 0, speed: 3))
        while !w.events.contains(where: { if case .balls = $0.event { return true } else { return false } }) {
            let before = w
            w.step()
            if w.events.isEmpty { continue }
            let p0 = before.balls.reduce(Vec.zero) { $0 + $1.vel }
            let p1 = w.balls.reduce(Vec.zero) { $0 + $1.vel }
            XCTAssertEqual(p0.x, p1.x, accuracy: 0.06)
            XCTAssertEqual(p0.y, p1.y, accuracy: 0.06)
            XCTAssertLessThan(w.energy, before.energy)
            XCTAssertGreaterThan(w.energy, before.energy * 0.85)
        }
    }

    func testEnergyNeverGrows() {
        var w = Game(config(.eightBall)).world()
        w.strike(0, Stroke(angle: -0.04, speed: 8))
        var last = w.energy
        while w.isMoving && w.time < 25 {
            w.step()
            XCTAssertLessThanOrEqual(w.energy, last + 1e-6)
            last = w.energy
        }
    }

    func testSlideBecomesRoll() {
        var w = world(.snooker, [(0, -1.2, 0)])
        w.strike(0, Stroke(angle: 0, speed: 2))
        func slip() -> Double { abs(w.balls[0].vel.x - w.radius * w.balls[0].roll.y) }
        XCTAssertEqual(slip(), 2, accuracy: 1e-9)
        for _ in 0..<60 { w.step() }
        XCTAssertLessThan(slip(), 1e-6)
        XCTAssertEqual(w.balls[0].vel.x, 2 * 5 / 7, accuracy: 0.06)
    }

    /// Where the cue ball ends after a full hit on a ball half a metre away.
    private func cueAfterFullHit(up: Double) -> Double {
        var w = world(.snooker, [(0, -0.5, 0), (1, 0, 0)])
        w.strike(0, Stroke(angle: 0, speed: 2.2, up: up))
        while w.isMoving && w.time < 2.2 { w.step() }
        return w.balls[0].pos.x
    }

    func testFollowAndDraw() {
        let contact = -2 * TableSpec.of(.snooker).ballRadius
        XCTAssertGreaterThan(cueAfterFullHit(up: 0.45), contact + 0.15)
        XCTAssertLessThan(cueAfterFullHit(up: -0.45), contact - 0.15)
    }

    func testCushionReboundAndSideSpin() {
        func exit(across: Double) -> Double {
            var w = world(.carom, [(0, 0, 0)])
            w.strike(0, Stroke(angle: .pi / 4, speed: 3, across: across))
            while w.events.isEmpty { w.step() }
            let v = w.balls[0].vel
            XCTAssertLessThan(v.y, 0)
            XCTAssertLessThan(v.length, 3)
            return atan2(v.x, -v.y)
        }
        let plain = exit(across: 0)
        // Going up and to the right, right side runs with the cushion and left side holds the ball back.
        XCTAssertGreaterThan(exit(across: 0.5), plain)
        XCTAssertLessThan(exit(across: -0.5), plain)
    }

    func testStraightPotDrops() {
        for kind in TableKind.allCases where kind != .carom {
            let g = TableGeometry.of(kind)
            for hole in g.pockets {
                let target = hole.mouth - hole.outward * 0.25
                let cue = target - hole.outward * 0.3
                var w = World(table: kind, balls: [Ball(id: 0, pos: cue), Ball(id: 1, pos: target)])
                w.strike(0, Stroke(angle: hole.outward.angle, speed: 1.6, up: -0.2))
                w.settle()
                XCTAssertEqual(w.ball(1)?.state, .potted, "\(kind) \(hole.index)")
                XCTAssertTrue(w.events.contains { if case .pocket(1, hole.index, _) = $0.event { return true } else { return false } })
            }
        }
    }

    func testAPocketCanRefuseABall() {
        // Along the cushion and too fast, the ball catches the jaw.
        var refused = 0, accepted = 0
        let spec = TableSpec.of(.snooker)
        for k in 0..<40 {
            let angle = Angle.degrees(-1 + Double(k) * 0.12)
            var w = world(.snooker, [(0, 0.5, spec.halfWidth - 0.09)])
            w.strike(0, Stroke(angle: angle, speed: 4.5))
            w.settle(limit: 1.2)
            let jaw = w.events.contains { if case .cushion(0, _, _, true) = $0.event { return true } else { return false } }
            if w.ball(0)?.state == .potted { accepted += 1 } else if jaw { refused += 1 }
        }
        XCTAssertGreaterThan(refused, 0)
        XCTAssertGreaterThan(accepted, 0)
    }

    func testNothingTunnelsAndEveryBallStaysOnTheTable() {
        for mode in GameMode.allCases {
            for k in 0..<12 {
                var w = Game(config(mode) { $0.seed = UInt64(k + 1) }).world()
                w.strike(0, Stroke(angle: Double(k) * 0.53, speed: 9.5, up: 0.2, across: 0.3))
                while w.isMoving && w.time < 25 {
                    w.step()
                    for (i, a) in w.balls.enumerated() where a.state == .table {
                        XCTAssertTrue(a.pos.x.isFinite && a.pos.y.isFinite)
                        XCTAssertLessThan(abs(a.pos.x), w.spec.halfLength + 0.1)
                        XCTAssertLessThan(abs(a.pos.y), w.spec.halfWidth + 0.1)
                        for b in w.balls[(i + 1)...] where b.state == .table && a.air == 0 && b.air == 0 {
                            XCTAssertGreaterThan(a.pos.distance(to: b.pos), 2 * w.radius - 0.004)
                        }
                    }
                }
                XCTAssertLessThan(w.time, 25)
            }
        }
    }

    func testTheSameShotGivesTheSameResult() {
        let game = Game(config(.snooker))
        func run() -> World {
            var w = game.world()
            w.strike(0, Stroke(angle: 0.08, speed: 6, up: 0.1, across: 0.4))
            w.settle()
            return w
        }
        let a = run(), b = run()
        XCTAssertEqual(a.balls, b.balls)
        XCTAssertEqual(a.events, b.events)
        XCTAssertGreaterThan(a.events.count, 5)
    }

    func testBreakSpreadsTheRack() {
        var potted = 0, spread = 0
        for k in 0..<20 {
            let game = Game(config(.eightBall) { $0.eightRules = .international; $0.seed = UInt64(k) })
            var w = game.world()
            let cue = game.position(of: 0)!
            let apex = game.spec.footSpot
            w.strike(0, Stroke(angle: (apex - cue).angle + Double(k - 10) * 0.0012, speed: 10))
            w.settle()
            let o = ShotOutcome(cue: 0, events: w.events, final: w)
            spread += o.railed.count
            potted += o.potted.filter { $0.ball != 0 }.count
        }
        XCTAssertGreaterThan(potted, 5)
        XCTAssertGreaterThan(spread, 20 * 5)
    }

    func testAnOverhitBreakCanLeaveTheTable() {
        var off = 0
        for k in 0..<60 {
            let game = Game(config(.eightBall) { $0.seed = UInt64(k) })
            var w = game.world()
            let cue = game.position(of: 0)!
            w.strike(0, Stroke(angle: (game.spec.footSpot - cue).angle + Double(k - 30) * 0.0009, speed: k % 2 == 0 ? 10.2 : 11.4))
            w.settle()
            if w.ball(0)?.state == .off { off += 1 }
            if k % 2 == 0 { XCTAssertNotEqual(w.ball(0)?.state, .off, "a normal break stays on the table") }
        }
        XCTAssertGreaterThan(off, 3)
    }

    func testClothSpeedChangesTheDistance() {
        func distance(_ cloth: ClothSpeed) -> Double {
            var w = World(table: .snooker, balls: [Ball(id: 0, pos: Vec(-1.7, 0.2))], cloth: cloth)
            w.strike(0, Stroke(angle: 0, speed: 0.9))
            w.settle()
            return w.balls[0].pos.x
        }
        XCTAssertLessThan(distance(.slow), distance(.normal))
        XCTAssertLessThan(distance(.normal), distance(.fast))
    }

    func testMiscueIsWeak() {
        var good = world(.snooker, [(0, -1, 0)]), bad = good
        good.strike(0, Stroke(angle: 0, speed: 3, up: 0.5))
        bad.strike(0, Stroke(angle: 0, speed: 3, across: 0.6))
        XCTAssertLessThan(bad.balls[0].vel.length, good.balls[0].vel.length * 0.5)
    }

    func testPreviewMatchesTheRealShot() {
        let w = world(.international, [(0, -0.5, 0.1), (1, 0.3, 0.05), (2, 0.8, -0.2)])
        let stroke = Stroke(angle: (Vec(0.3, 0.05) - Vec(-0.5, 0.1)).angle + 0.02, speed: 2)
        let preview = AimPreview.of(w, cue: 0, stroke: stroke, reach: 0.4)
        XCTAssertEqual(preview.target, 1)
        var real = w
        real.strike(0, stroke)
        while real.events.isEmpty { real.step() }
        guard case .balls(_, _, _, let at) = real.events[0].event else { return XCTFail("no contact") }
        let ghost = Vec(0.3, 0.05) + (at - Vec(0.3, 0.05)) * 2
        XCTAssertEqual(preview.ghost!.x, ghost.x, accuracy: 1e-9)
        XCTAssertEqual(preview.ghost!.y, ghost.y, accuracy: 1e-9)
        XCTAssertEqual(w.balls[0].pos, Vec(-0.5, 0.1))
    }

    func testPreviewFollowsCushions() {
        let w = world(.international, [(0, 0, 0)])
        let preview = AimPreview.of(w, cue: 0, stroke: Stroke(angle: .pi / 3, speed: 3), reach: 0.4)
        XCTAssertNil(preview.target)
        XCTAssertGreaterThan(preview.cuePath.count, 2)
    }
}
