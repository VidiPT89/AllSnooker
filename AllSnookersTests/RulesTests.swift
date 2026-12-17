import XCTest
#if canImport(SnookersCore)
@testable import SnookersCore
#else
@testable import AllSnookers
#endif

final class EightBallTests: XCTestCase {
    private func game(_ change: (inout MatchConfig) -> Void = { _ in }) -> Game {
        var g = Game(config(.eightBall, change), firstPlayer: 0)
        g.scripted([hit(0, 1), rail(1), rail(2), rail(3), rail(4)])
        g.turn = 0
        g.visits = 1
        return g
    }

    func testRackHasTheBlackInTheMiddle() {
        for seed in 1...20 {
            let g = Game(config(.eightBall) { $0.seed = UInt64(seed) })
            XCTAssertEqual(g.balls.map(\.id), Array(0...15))
            let apex = g.spec.footSpot
            XCTAssertEqual(g.position(of: 8)!.x, apex.x + 2 * 0.0573 * 0.866, accuracy: 0.002)
        }
    }

    func testFirstPotAfterTheBreakDecidesTheGroups() {
        var g = Game(config(.eightBall), firstPlayer: 0)
        var r = g.scripted([hit(0, 1), drop(3)])
        XCTAssertTrue(r.keepsTurn)
        XCTAssertNil(g.groups[0], "a pot on the break leaves the table open")
        r = g.scripted([hit(0, 12), drop(12), drop(2)])
        XCTAssertEqual(g.groups, [.high, .low])
        XCTAssertTrue(r.notices.contains(.groups(player: 0, .high)))
        XCTAssertEqual(g.turn, 0)
    }

    func testWrongBallGivesTwoShots() {
        var g = game()
        g.groups = [.low, .high]
        let r = g.scripted([hit(0, 10)])
        XCTAssertEqual(r.foul, .wrongBall)
        XCTAssertEqual(g.turn, 1)
        XCTAssertEqual(g.visits, 2)
        XCTAssertEqual(g.inHand, .no)
        g.scripted([hit(0, 10)])
        XCTAssertEqual(g.turn, 1, "the first of the two shots is spent")
        g.scripted([hit(0, 10)])
        XCTAssertEqual(g.turn, 0)
    }

    func testHouseRuleBallInHand() {
        var g = game { $0.house.penalty = .ballInHand }
        g.scripted([hit(0, 1), drop(0)])
        XCTAssertEqual(g.turn, 1)
        XCTAssertEqual(g.inHand, .anywhere)
        XCTAssertTrue(g.has(0))
    }

    func testScratchWithTwoShotsPlaysFromBaulk() {
        var g = game()
        g.scripted([hit(0, 1), drop(0)])
        XCTAssertEqual(g.inHand, .baulk)
        XCTAssertEqual(g.visits, 2)
        XCTAssertFalse(g.canPlace(Vec(0.3, 0)))
        XCTAssertTrue(g.canPlace(g.nearestPlacement(to: Vec(0.3, 0))))
    }

    private func onBlack(_ black: HouseRules.BlackPocket) -> Game {
        var g = game { $0.house.black = black }
        g.groups = [.low, .high]
        g.keep([0, 8, 9, 10])
        g.lastPocket = [0, nil]
        return g
    }

    func testBlackInTheCalledPocket() {
        var g = onBlack(.called)
        XCTAssertTrue(g.needsCall)
        XCTAssertEqual(g.scripted([hit(0, 8), drop(8, 4)], pocket: 4).matchWinner, 0)
        g = onBlack(.called)
        let r = g.scripted([hit(0, 8), drop(8, 5)], pocket: 4)
        XCTAssertEqual(r.matchWinner, 1)
        XCTAssertTrue(r.notices.contains(.blackWrongPocket))
    }

    func testBlackInTheOppositePocket() {
        var g = onBlack(.opposite)
        XCTAssertFalse(g.needsCall)
        XCTAssertEqual(g.requiredBlackPocket(0), 2)
        XCTAssertEqual(g.scripted([hit(0, 8), drop(8, 2)]).matchWinner, 0)
        g = onBlack(.opposite)
        XCTAssertEqual(g.scripted([hit(0, 8), drop(8, 3)]).matchWinner, 1)
    }

    func testBlackInAnyPocket() {
        var g = onBlack(.any)
        XCTAssertFalse(g.needsCall)
        XCTAssertEqual(g.scripted([hit(0, 8), drop(8, 5)]).matchWinner, 0)
    }

    func testBlackTooSoonOrWithTheWhiteLoses() {
        var g = game()
        g.groups = [.low, .high]
        var r = g.scripted([hit(0, 1), drop(8)])
        XCTAssertEqual(r.matchWinner, 1)
        XCTAssertTrue(r.notices.contains(.blackTooSoon))
        g = onBlack(.any)
        r = g.scripted([hit(0, 8), drop(8), drop(0)])
        XCTAssertEqual(r.matchWinner, 1)
        // The last ball of the group and the black in the same shot are still too soon.
        g = game()
        g.groups = [.low, .high]
        g.keep([0, 1, 8, 9])
        XCTAssertEqual(g.scripted([hit(0, 1), drop(1), drop(8)]).matchWinner, 1)
    }

    func testBlackOnTheBreakIsRespotted() {
        var g = Game(config(.eightBall), firstPlayer: 0)
        let r = g.scripted([hit(0, 1), drop(8)])
        XCTAssertNil(r.frameWinner)
        XCTAssertTrue(g.has(8))
        XCTAssertEqual(g.balls.filter { $0.id == 8 }.count, 1)
    }

    func testInternationalRules() {
        var g = Game(config(.eightBall) { $0.eightRules = .international }, firstPlayer: 0)
        g.isBreak = false
        XCTAssertEqual(g.scripted([hit(0, 1)]).foul, .noCushion)
        XCTAssertEqual(g.inHand, .anywhere)
        // Dropped, but not where it was called.
        g.turn = 0
        var r = g.scripted([hit(0, 1), drop(1, 2)], call: 1, pocket: 3)
        XCTAssertNil(r.foul)
        XCTAssertFalse(r.keepsTurn)
        XCTAssertTrue(r.notices.contains(.notAsCalled))
        XCTAssertNil(g.groups[0])
        g.turn = 0
        r = g.scripted([hit(0, 2), drop(2, 2)], call: 2, pocket: 2)
        XCTAssertTrue(r.keepsTurn)
        XCTAssertEqual(g.groups[0], .low)
    }

    private func strict(_ rules: EightRules) -> Game { Game(config(.eightBall) { $0.eightRules = rules }, firstPlayer: 0) }

    func testAWeakBreakIsAChoiceAndNotAFoul() {
        for rules in [EightRules.portuguese, .international] {
            var g = strict(rules)
            let before = g.balls
            let r = g.scripted([hit(0, 1), rail(1), rail(2)], moving: [1: Vec(0.1, 0.1)])
            XCTAssertNil(r.foul)
            XCTAssertEqual(g.decision, .weakBreak)
            XCTAssertEqual(g.turn, 1)
            var same = g, again = g, mine = g
            same.decide(.play)
            XCTAssertEqual(same.turn, 1)
            XCTAssertFalse(same.isBreak)
            XCTAssertEqual(same.balls, g.balls)
            again.decide(.passBack)
            XCTAssertEqual(again.turn, 0)
            XCTAssertTrue(again.isBreak)
            mine.decide(.replace)
            XCTAssertEqual(mine.turn, 1)
            XCTAssertTrue(mine.isBreak)
            XCTAssertEqual(mine.balls.count, 16)
            XCTAssertNotEqual(mine.balls, before, "a new rack, not the same one")
            XCTAssertEqual(mine.breaker, 0, "the order of the breaks does not change")
        }
        var cafe = strict(.cafe)
        cafe.scripted([hit(0, 1)])
        XCTAssertNil(cafe.decision)
    }

    func testAFoulOnTheBreakGivesTheWhiteBehindTheLine() {
        for rules in [EightRules.portuguese, .international] {
            var g = strict(rules)
            XCTAssertEqual(g.scripted([hit(0, 1), drop(1), drop(0)]).foul, .cuePotted)
            XCTAssertEqual(g.inHand, .baulk)
            XCTAssertTrue(g.canPlace(g.position(of: 0)!))
            XCTAssertNil(g.decision)
            // A ball off the table: the white may stay where it stopped.
            g = strict(rules)
            let r = g.scripted([hit(0, 1), .off(3)], moving: [0: Vec(0.2, 0.3)])
            XCTAssertEqual(r.foul, .offTable)
            XCTAssertEqual(g.inHand, .baulk)
            XCTAssertEqual(g.position(of: 0), Vec(0.2, 0.3))
            XCTAssertFalse(g.has(3))
        }
    }

    func testTheWhiteCrossesTheLineAfterAFoulOnTheBreak() {
        for rules in [EightRules.portuguese, .international] {
            var start = strict(rules)
            let line = start.spec.baulkX
            let behind = Vec(line - 0.2, 0.3), past = Vec(line + 0.3, 0.3)
            start.scripted([hit(0, 1), drop(0)], moving: [1: behind, 2: past])
            XCTAssertTrue(start.mustCrossLine)
            XCTAssertFalse(start.legalTargets().contains(1))
            XCTAssertTrue(start.legalTargets().contains(2))
            func contact(_ id: Int, _ at: Vec) -> TableEvent { .balls(0, id, speed: 1, at: at) }
            var g = start
            XCTAssertEqual(g.scripted([contact(1, behind), rail(1)]).foul, .behindLine)
            XCTAssertEqual(g.inHand, .anywhere)
            XCTAssertFalse(g.mustCrossLine)
            // Up the table first, and back: good.
            g = start
            XCTAssertNil(g.scripted([rail(0, x: 0.8), contact(1, behind), rail(1)]).foul)
            g = start
            XCTAssertNil(g.scripted([contact(2, past), rail(2)]).foul)
            // Right past the line: what counts is where the ball was, not the point of contact.
            g = start
            g.balls[g.balls.firstIndex { $0.id == 2 }!].pos = Vec(line + 0.01, 0.3)
            XCTAssertNil(g.scripted([contact(2, Vec(line - 0.01, 0.3)), rail(2)]).foul)
            // Only the first shot.
            XCTAssertNil(g.scripted([contact(1, behind), rail(1)]).foul)
        }
    }

    func testABallThatDoesNotCountIsNotAPot() {
        var g = game()
        g.groups = [.low, .high]
        g.turn = 0
        g.visits = 1
        g.scripted([hit(0, 2), drop(10)])
        XCTAssertEqual(g.stats[0].pots, 0)
        g.turn = 0
        g.scripted([hit(0, 2), drop(2)])
        XCTAssertEqual(g.stats[0].pots, 1)
        XCTAssertEqual(g.stats[0].potShots, 1)
    }

    func testTheBlackOnTheBreakInCompetition() {
        var g = strict(.portuguese)
        g.scripted([hit(0, 1), drop(8)])
        XCTAssertEqual(g.decision, .blackOnBreak)
        XCTAssertEqual(g.turn, 0)
        XCTAssertTrue(g.has(8))
        g.decide(.replace)
        XCTAssertTrue(g.isBreak)
        XCTAssertEqual(g.turn, 0)
        g.scripted([hit(0, 1), drop(8), drop(0)])
        XCTAssertEqual(g.decision, .blackOnBreak)
        XCTAssertEqual(g.turn, 1)
        g.decide(.play)
        XCTAssertEqual(g.inHand, .baulk)
        XCTAssertFalse(g.isBreak)
    }

    func testPortugueseCompetitionRules() {
        var g = strict(.portuguese)
        XCTAssertEqual(g.table, .portuguese)
        XCTAssertEqual(g.spec.length, 2.22)
        XCTAssertFalse(g.needsCall)
        g.scripted([hit(0, 1), drop(5)])
        XCTAssertNil(g.groups[0], "the break does not choose the group")
        XCTAssertTrue(g.needsCall)
        // Another ball than the one called: the table stays open and the turn passes.
        var r = g.scripted([hit(0, 1), drop(9, 4)], call: 1, pocket: 2)
        XCTAssertNil(r.foul)
        XCTAssertEqual(g.turn, 1)
        XCTAssertNil(g.groups[1])
        // The group is that of the called ball, even when another drops first.
        r = g.scripted([hit(0, 2), drop(10, 4), drop(2, 2)], call: 2, pocket: 2)
        XCTAssertTrue(r.keepsTurn)
        XCTAssertEqual(g.groups[1], .low)
        XCTAssertEqual(g.scripted([hit(0, 11), drop(11)]).foul, .wrongBall)
        XCTAssertEqual(g.inHand, .anywhere)
        g.turn = 1
        g.keep([0, 8, 12])
        XCTAssertEqual(g.scripted([hit(0, 8), drop(8, 3)], call: 8, pocket: 2).matchWinner, 0)
        g = strict(.portuguese)
        g.isBreak = false
        g.groups = [.low, .high]
        g.keep([0, 8, 12])
        XCTAssertEqual(g.scripted([hit(0, 8), .off(8)]).matchWinner, 1)
    }

    func testBestOfThree() {
        var g = game { $0.bestOf = 3; $0.house.black = .any }
        for expected in [1, 2] {
            g.isBreak = false
            g.turn = 0
            g.groups = [.low, .high]
            g.keep([0, 8, 9])
            let r = g.scripted([hit(0, 8), drop(8)])
            XCTAssertEqual(r.frameWinner, 0)
            XCTAssertEqual(g.frames[0], expected)
            g.nextFrame()
        }
        XCTAssertEqual(g.matchWinner, 0)
    }
}

final class NineBallTests: XCTestCase {
    private func game() -> Game {
        var g = Game(config(.nineBall), firstPlayer: 0)
        g.scripted([hit(0, 1), drop(5)])
        g.pushAvailable = false
        return g
    }

    func testLowestBallFirst() {
        var g = game()
        XCTAssertEqual(g.legalTargets(), [1])
        XCTAssertEqual(g.scripted([hit(0, 2), drop(2)]).foul, .wrongBall)
        XCTAssertEqual(g.turn, 1)
        XCTAssertEqual(g.inHand, .anywhere)
        XCTAssertTrue(g.scripted([hit(0, 1), drop(1)]).keepsTurn)
        XCTAssertEqual(g.legalTargets(), [3])
    }

    func testTheNineWinsInCombination() {
        var g = game()
        XCTAssertEqual(g.scripted([hit(0, 1), hit(1, 9), drop(9)]).matchWinner, 0)
    }

    func testTheNineOnAFoulComesBack() {
        var g = game()
        let r = g.scripted([hit(0, 4), drop(9)])
        XCTAssertNil(r.frameWinner)
        XCTAssertTrue(g.has(9))
    }

    func testThreeFoulsInARowLose() {
        var g = game()
        for i in 1...3 {
            g.turn = 0
            let r = g.scripted([hit(0, 9)])
            XCTAssertEqual(r.matchWinner, i == 3 ? 1 : nil)
            XCTAssertEqual(r.notices.contains(.warnTwoFouls), i == 2)
        }
    }

    func testALegalShotClearsTheFoulCount() {
        var g = game()
        g.scripted([hit(0, 9)])
        g.turn = 0
        g.scripted([hit(0, 1), rail(1)])
        XCTAssertEqual(g.foulsInRow[0], 0)
    }

    func testPushOut() {
        var g = Game(config(.nineBall), firstPlayer: 0)
        g.scripted([hit(0, 1), drop(5)])
        XCTAssertTrue(g.pushAvailable)
        XCTAssertNil(g.scripted([rail(0)], push: true).foul)
        XCTAssertEqual(g.decision, .push)
        XCTAssertEqual(g.turn, 1)
        g.decide(.passBack)
        XCTAssertEqual(g.turn, 0)
        XCTAssertFalse(g.pushAvailable)
    }
}

final class TenBallTests: XCTestCase {
    private func game() -> Game {
        var g = Game(config(.tenBall), firstPlayer: 0)
        g.scripted([hit(0, 1), drop(5)])
        g.pushAvailable = false
        return g
    }

    func testTheRack() {
        for seed in 1...20 {
            let g = Game(config(.tenBall) { $0.seed = UInt64(seed) })
            XCTAssertEqual(g.balls.map(\.id), Array(0...10))
            XCTAssertEqual(g.position(of: 1)!.distance(to: g.spec.footSpot), 0, accuracy: 0.001)
            let row = g.balls.filter { abs($0.pos.x - g.position(of: 10)!.x) < 0.005 }
            XCTAssertEqual(row.count, 3, "the 10 is in the middle of the row of three")
            XCTAssertEqual(g.position(of: 10)!.y, 0, accuracy: 0.001)
        }
    }

    func testOnlyTheCalledBallCounts() {
        var g = game()
        XCTAssertTrue(g.needsCall)
        XCTAssertTrue(g.scripted([hit(0, 1), drop(1, 2)], call: 1, pocket: 2).keepsTurn)
        XCTAssertEqual(g.legalTargets(), [2])
        let r = g.scripted([hit(0, 2), drop(2, 3)], call: 2, pocket: 4)
        XCTAssertNil(r.foul)
        XCTAssertEqual(g.decision, .notCalled)
        XCTAssertEqual(g.turn, 1)
        XCTAssertFalse(g.has(2), "it stays down")
        g.decide(.passBack)
        XCTAssertEqual(g.turn, 0)
    }

    func testTheTenComesBackUntilItIsTheLast() {
        var g = game()
        var r = g.scripted([hit(0, 1), hit(1, 10), drop(10, 2)], call: 10, pocket: 2)
        XCTAssertNil(r.matchWinner)
        XCTAssertTrue(r.keepsTurn)
        XCTAssertTrue(g.has(10))
        XCTAssertTrue(r.notices.contains(.respottedTen))
        g.keep([0, 9, 10])
        r = g.scripted([hit(0, 9), drop(9, 2), drop(10, 3)], call: 9, pocket: 2)
        XCTAssertNil(r.matchWinner)
        XCTAssertTrue(g.has(10))
        // In the wrong pocket it also comes back.
        r = g.scripted([hit(0, 10), drop(10, 5)], call: 10, pocket: 2)
        XCTAssertNil(r.matchWinner)
        XCTAssertTrue(g.has(10))
        XCTAssertEqual(g.decision, .notCalled)
        g.decide(.passBack)
        XCTAssertEqual(g.scripted([hit(0, 10), drop(10, 2)], call: 10, pocket: 2).matchWinner, 0)
    }

    func testTheTenOnTheBreakIsRespotted() {
        var g = Game(config(.tenBall), firstPlayer: 0)
        let r = g.scripted([hit(0, 1), drop(10)])
        XCTAssertNil(r.matchWinner)
        XCTAssertTrue(r.keepsTurn)
        XCTAssertTrue(g.has(10))
        XCTAssertTrue(g.pushAvailable)
    }

    func testNoPushOutAfterAFoulOnTheBreak() {
        for mode in [GameMode.nineBall, .tenBall] {
            var g = Game(config(mode), firstPlayer: 0)
            g.scripted([hit(0, 1), drop(0)])
            XCTAssertFalse(g.pushAvailable, mode.rawValue)
        }
    }

    func testThreeFoulsInARowLose() {
        var g = game()
        for i in 1...3 {
            g.turn = 0
            XCTAssertEqual(g.scripted([hit(0, 9)]).matchWinner, i == 3 ? 1 : nil)
        }
    }
}

final class BlackballTests: XCTestCase {
    private func game() -> Game {
        var g = Game(config(.blackball), firstPlayer: 0)
        g.scripted([hit(0, 1), drop(1)])
        g.groups = [.low, .high]
        return g
    }

    func testFoulGivesAFreeShotAndThenAVisit() {
        var g = game()
        let r = g.scripted([hit(0, 9), rail(9)])
        XCTAssertEqual(r.foul, .wrongBall)
        XCTAssertTrue(g.freeShot)
        // Any ball may be hit first on the free shot.
        XCTAssertNil(g.scripted([hit(0, 3), rail(3)]).foul)
        XCTAssertEqual(g.turn, 1)
        XCTAssertFalse(g.freeShot)
        g.scripted([hit(0, 9), rail(9)])
        XCTAssertEqual(g.turn, 0)
    }

    func testPottingOnlyTheRivalsBallIsAFoul() {
        var g = game()
        XCTAssertEqual(g.scripted([hit(0, 2), drop(9)]).foul, .wrongPot)
    }

    func testWeakBreakAndCushionAfterContact() {
        var g = Game(config(.blackball), firstPlayer: 0)
        XCTAssertEqual(g.scripted([hit(0, 1), rail(1)]).foul, .weakBreak)
        g = game()
        XCTAssertEqual(g.scripted([hit(0, 2)]).foul, .noCushion)
    }

    func testBlackAtTheEnd() {
        var g = game()
        g.keep([0, 8, 9])
        XCTAssertEqual(g.scripted([hit(0, 8), drop(8)]).matchWinner, 0)
    }
}

final class SnookerTests: XCTestCase {
    private let black = Snooker.ball(value: 7), blue = Snooker.ball(value: 5), yellow = Snooker.ball(value: 2)

    private func game(_ change: (inout MatchConfig) -> Void = { _ in }) -> Game { Game(config(.snooker, change), firstPlayer: 0) }

    func testRacks() {
        for reds in [15, 10, 6] {
            let g = game { $0.reds = reds }
            XCTAssertEqual(g.redsLeft, reds)
            XCTAssertEqual(g.balls.count, reds + 7)
            let w = g.world()
            for (i, a) in w.balls.enumerated() {
                for b in w.balls[(i + 1)...] { XCTAssertGreaterThan(a.pos.distance(to: b.pos), 2 * w.radius - 0.0002, "\(a.id) \(b.id)") }
            }
        }
    }

    func testRedThenColourThenRed() {
        var g = game()
        XCTAssertEqual(g.pointsLeft, 147)
        XCTAssertEqual(g.scripted([hit(0, 1), drop(1)]).points, 1)
        XCTAssertEqual(g.on, .colour)
        let r = g.scripted([hit(0, black), drop(black)], nominated: black)
        XCTAssertEqual(r.points, 7)
        XCTAssertEqual(g.position(of: black), g.spec.colourSpot(7))
        XCTAssertEqual(g.on, .red)
        XCTAssertEqual(g.run, 8)
        XCTAssertEqual(g.points, [8, 0])
        XCTAssertEqual(g.pointsLeft, 14 * 8 + 27)
        g.scripted([hit(0, 2)])
        XCTAssertEqual(g.turn, 1)
        XCTAssertEqual(g.stats[0].bestRun, 8)
    }

    func testFoulValues() {
        var g = game()
        XCTAssertEqual(g.scripted([]).points, 4)
        XCTAssertEqual(g.points, [0, 4])
        g = game()
        XCTAssertEqual(g.scripted([hit(0, black)]).points, 7)
        g = game()
        g.scripted([hit(0, 1), drop(1)])
        XCTAssertEqual(g.scripted([hit(0, yellow)], nominated: blue).points, 5)
        g = game()
        XCTAssertEqual(g.scripted([hit(0, 1), drop(1), drop(0)]).points, 4)
        XCTAssertEqual(g.inHand, .baulk)
        XCTAssertFalse(g.has(1), "a red potted on a foul stays down")
    }

    func testRespotWhenTheSpotIsTaken() {
        var g = game()
        g.scripted([hit(0, 1), drop(1)])
        // The blue sits on the black spot: the black goes to the highest free one, its own being taken.
        g.scripted([hit(0, black), drop(black)], nominated: black, moving: [blue: g.spec.colourSpot(7)])
        XCTAssertEqual(g.position(of: black), g.spec.colourSpot(5))
    }

    func testRespotWhenEverySpotIsTaken() {
        var g = game()
        g.scripted([hit(0, 1), drop(1)])
        var moving: [Int: Vec] = [2: g.spec.colourSpot(7), 3: g.spec.colourSpot(6)]
        for v in 2...5 { moving[Snooker.ball(value: v)] = g.spec.colourSpot(v) }
        moving[Snooker.ball(value: 6)] = Vec(0.4, 0.5)
        g.scripted([hit(0, black), drop(black)], nominated: black, moving: moving)
        let p = g.position(of: black)!
        XCTAssertEqual(p.y, 0)
        XCTAssertEqual(p.x, g.spec.colourSpot(7).x + 2 * g.spec.ballRadius, accuracy: 0.003)
    }

    func testColoursInOrder() {
        var g = game()
        g.keep([0] + Array(16...21))
        g.on = .sequence(2)
        XCTAssertEqual(g.pointsLeft, 27)
        for v in 2...7 {
            let id = Snooker.ball(value: v)
            XCTAssertEqual(g.legalTargets(), [id])
            let r = g.scripted([hit(0, id), drop(id)])
            XCTAssertEqual(r.points, v)
            if v == 7 { XCTAssertEqual(r.matchWinner, 0) }
        }
        XCTAssertEqual(g.points[0], 27)
    }

    func testTheColourAfterTheLastRedComesBack() {
        var g = game()
        g.keep([0, 1] + Array(16...21))
        g.scripted([hit(0, 1), drop(1)])
        g.scripted([hit(0, black), drop(black)], nominated: black)
        XCTAssertTrue(g.has(black))
        XCTAssertEqual(g.on, .sequence(2))
    }

    func testFreeBallAfterAFoulThatSnookers() {
        var g = game()
        g.keep([0, 1, blue, black])
        // The blue stands between the white and the only red.
        let r = g.scripted([hit(0, blue)], moving: [0: Vec(-0.5, 0), blue: Vec(-0.35, 0), 1: Vec(0.6, 0)])
        XCTAssertTrue(r.notices.contains(.freeBall))
        XCTAssertTrue(g.freeBall)
        g.decide(.play)
        let shot = g.scripted([hit(0, blue), drop(blue)], nominated: blue)
        XCTAssertEqual(shot.points, 1, "the free ball counts as a red")
        XCTAssertTrue(g.has(blue))
        XCTAssertEqual(g.on, .colour)
    }

    func testFoulAndAMissPutsTheBallsBack() {
        var g = game()
        let before = g.balls
        let r = g.scripted([], moving: [0: Vec(0.2, 0.7)])
        XCTAssertTrue(r.notices.contains(.miss))
        XCTAssertEqual(g.decision, .miss)
        g.decide(.replace)
        XCTAssertEqual(g.balls, before)
        XCTAssertEqual(g.turn, 0)
        XCTAssertEqual(g.points, [0, 4])
        XCTAssertEqual(g.on, .red)
    }

    func testPassBack() {
        var g = game()
        g.scripted([hit(0, 1), drop(0)])
        XCTAssertEqual(g.decision, .foul)
        XCTAssertEqual(g.turn, 1)
        g.decide(.passBack)
        XCTAssertEqual(g.turn, 0)
    }

    func testATieGoesToARespottedBlack() {
        var g = game()
        g.keep([0, black])
        g.on = .sequence(7)
        g.points = [20, 27]
        let r = g.scripted([hit(0, black), drop(black)])
        XCTAssertNil(r.frameWinner)
        XCTAssertTrue(r.notices.contains(.respottedBlack))
        XCTAssertTrue(g.blackDecider)
        XCTAssertEqual(g.position(of: black), g.spec.colourSpot(7))
        XCTAssertEqual(g.inHand, .baulk)
        let p = g.turn
        XCTAssertEqual(g.scripted([hit(0, black), drop(0)]).matchWinner, 1 - p)
    }
}

final class CaromTests: XCTestCase {
    func testFreeGame() {
        var g = Game(config(.carom), firstPlayer: 0)
        XCTAssertTrue(g.scripted([hit(0, 1), hit(0, 2)]).keepsTurn)
        XCTAssertEqual(g.points, [1, 0])
        g.scripted([hit(0, 1), rail(0)])
        XCTAssertEqual(g.turn, 1)
        XCTAssertEqual(g.cueBall, 1)
        // The second player has the yellow ball.
        g.scripted([hit(1, 2), hit(1, 0)])
        XCTAssertEqual(g.points, [1, 1])
    }

    func testThreeCushions() {
        var g = Game(config(.carom) { $0.carom = .threeCushion }, firstPlayer: 0)
        XCTAssertTrue(g.scripted([hit(0, 1), rail(0), rail(0), rail(0), hit(0, 2)]).keepsTurn)
        XCTAssertTrue(g.scripted([rail(0), rail(0), hit(0, 1), rail(0), hit(0, 2)]).keepsTurn)
        XCTAssertFalse(g.scripted([hit(0, 1), rail(0), rail(0), hit(0, 2), rail(0)]).keepsTurn)
        XCTAssertEqual(g.points, [2, 0])
    }

    func testReachingTheTargetWins() {
        var g = Game(config(.carom), firstPlayer: 0)
        for k in 1...10 { XCTAssertEqual(g.scripted([hit(0, 1), hit(0, 2)]).matchWinner, k == 10 ? 0 : nil) }
        XCTAssertEqual(g.stats[0].bestRun, 10)
    }
}
