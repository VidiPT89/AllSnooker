import XCTest
#if canImport(SnookersCore)
@testable import SnookersCore
#else
@testable import AllSnookers
#endif

final class RivalTests: XCTestCase {
    struct Summary { var shots = 0; var pots = 0; var fouls = 0; var winner: Int?; var points = [0, 0]; var best = [0, 0] }

    /// Two rivals play a whole match against each other.
    static func play(_ c: MatchConfig, _ players: [Rival], limit: Int = 500) -> Summary {
        var g = Game(c)
        var s = Summary()
        while g.matchWinner == nil && s.shots < limit {
            if g.frameWinner != nil { g.nextFrame() }
            let me = players[g.turn]
            if g.decision != nil { g.decide(me.decide(g)); continue }
            let plan = me.plan(g, seed: c.seed &* 31 &+ UInt64(s.shots))
            if let p = plan.placement { g.place(p) }
            let (r, _) = g.simulate(plan.shot)
            s.shots += 1
            if r.foul != nil { s.fouls += 1 } else if !r.potted.isEmpty || r.points > 0 { s.pots += 1 }
        }
        s.winner = g.matchWinner
        s.points = g.points
        s.best = g.stats.map(\.bestRun)
        return s
    }

    func testEveryGameEndsAtEveryLevel() {
        let verbose = ProcessInfo.processInfo.environment["RIVAL_REPORT"] != nil
        for mode in GameMode.allCases {
            for level in RivalLevel.allCases {
                var total = Summary()
                let games = verbose ? 6 : 1
                let clock = Date()
                for k in 0..<games {
                    let c = config(mode) { $0.seed = UInt64(k * 17 + 3); $0.reds = 6; $0.caromTarget = 10 }
                    let s = RivalTests.play(c, [Rival(id: .mestre, level: level), Rival(id: RivalID.allCases[k % 4], level: level)])
                    XCTAssertNotNil(s.winner, "\(mode) \(level)")
                    total.shots += s.shots
                    total.pots += s.pots
                    total.fouls += s.fouls
                    total.best[0] = max(total.best[0], s.best.max()!)
                }
                if verbose {
                    print(String(format: "%@ %@ shots/game %.0f pot %.0f%% foul %.0f%% best %d time/shot %.0f ms", mode.rawValue, level.rawValue,
                                 Double(total.shots) / Double(games), 100 * Double(total.pots) / Double(total.shots),
                                 100 * Double(total.fouls) / Double(total.shots), total.best[0],
                                 1000 * Date().timeIntervalSince(clock) / Double(total.shots)))
                }
            }
        }
    }

    func testTheRivalCrossesTheLineAfterAFoulOnTheBreak() {
        for k in 0..<12 {
            var g = Game(config(.eightBall) { $0.eightRules = .portuguese; $0.seed = UInt64(k + 1) }, firstPlayer: 0)
            // A real break, and then the white in a pocket.
            var w = g.world()
            w.strike(0, Stroke(angle: (g.spec.footSpot - g.position(of: 0)!).angle, speed: 9))
            w.settle()
            if let i = w.index(of: 0) { w.balls[i].state = .potted }
            _ = g.play(Shot(stroke: Stroke(angle: 0, speed: 9)), outcome: outcome([hit(0, 1), drop(0)]), world: w)
            XCTAssertTrue(g.mustCrossLine)
            let plan = Rival(id: .mestre, level: .champion).plan(g, seed: UInt64(k))
            if let p = plan.placement { g.place(p) }
            XCTAssertNotEqual(g.simulate(plan.shot).0.foul, .behindLine, "\(k)")
        }
    }

    func testEightBallEndsUnderEveryRule() {
        for rules in EightRules.allCases {
            for k in 1...3 {
                let c = config(.eightBall) { $0.seed = UInt64(k * 29); $0.eightRules = rules }
                XCTAssertNotNil(RivalTests.play(c, [Rival(id: .mestre, level: .cafe), Rival(id: .muralha, level: .champion)]).winner, "\(rules) \(k)")
            }
        }
    }

    func testTheChampionBeatsTheBeginner() {
        for mode in [GameMode.eightBall, .nineBall, .tenBall, .snooker] {
            var wins = 0
            for k in 0..<6 {
                let c = config(mode) { $0.seed = UInt64(k + 1); $0.reds = 6 }
                if RivalTests.play(c, [Rival(id: .mestre, level: .champion), Rival(id: .mestre, level: .beginner)]).winner == 0 { wins += 1 }
            }
            XCTAssertGreaterThanOrEqual(wins, 5, mode.rawValue)
        }
    }

    func testThePlanIsTheSameForTheSameSeed() {
        let g = Game(config(.snooker))
        let r = Rival(id: .tabelas, level: .cafe)
        XCTAssertEqual(r.plan(g, seed: 9), r.plan(g, seed: 9))
    }

    func testPlacementIsAlwaysLegal() {
        for mode in [GameMode.eightBall, .nineBall, .tenBall, .blackball, .snooker] {
            for level in RivalLevel.allCases {
                var g = Game(config(mode), firstPlayer: 0)
                g.isBreak = false
                let plan = Rival(id: .mestre, level: level).plan(g, seed: 4)
                if let p = plan.placement { XCTAssertTrue(g.canPlace(p), "\(mode) \(level)") }
            }
        }
    }

    func testTheWallPlaysSafeMoreThanTheSpark() {
        var g = Game(config(.snooker), firstPlayer: 0)
        g.inHand = .no
        g.isBreak = false
        g.keep([0, 1, 2] + Array(16...21))
        g.balls = g.balls.map {
            var s = $0
            if s.id == 0 { s.pos = Vec(0.1, 0.35) }
            if s.id == 1 { s.pos = Vec(1.0, -0.45) }
            if s.id == 2 { s.pos = Vec(-1.1, -0.6) }
            return s
        }
        XCTAssertNotNil(Rival(id: .faisca, level: .cafe).plan(g, seed: 1).shot.calledPocket)
        XCTAssertNil(Rival(id: .muralha, level: .cafe).plan(g, seed: 1).shot.calledPocket)
    }
}
