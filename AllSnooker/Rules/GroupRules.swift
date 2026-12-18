import Foundation

/// 8-Ball, by café, Portuguese competition or international rules, and Blackball.
extension Game {
    mutating func playGroups(_ shot: Shot, _ o: ShotOutcome, before: [Spot]) -> ShotReport {
        var report = ShotReport()
        let p = turn, q = other
        let wasBreak = isBreak
        let wasFree = freeShot
        let blackball = config.mode == .blackball
        let strict = blackball || config.eightRules != .cafe
        isBreak = false
        freeShot = false
        // After a foul on the break, a ball behind the line is only good once the white has been past it.
        func isBehind(_ id: Int) -> Bool { before.first { $0.id == id }.map { $0.pos.x <= spec.baulkX + 1e-9 } ?? false }
        let stayedBehind = mustCrossLine && isBehind(0) && o.reach <= spec.baulkX && o.firstContact.map(isBehind) == true
        mustCrossLine = false

        // The state before the shot: the balls that dropped were still there.
        let gone = o.potted.map(\.ball) + o.off
        let mine = groups[p]
        let onBlack = mine != nil && !(balls.map(\.id) + gone).contains { mine!.contains($0) }

        // MARK: Fouls
        var foul: FoulKind?
        if o.cuePotted {
            foul = .cuePotted
        } else if !o.off.isEmpty {
            foul = .offTable
        } else if let first = o.firstContact {
            if stayedBehind { foul = .behindLine }
            if foul == nil && !wasBreak && !wasFree {
                if let mine {
                    if onBlack ? first != 8 : !mine.contains(first) { foul = .wrongBall }
                } else if first == 8 {
                    foul = .wrongBall
                }
            }
            if foul == nil && strict && !wasBreak && !o.railAfterContact && o.potted.isEmpty { foul = .noCushion }
        } else {
            foul = .noContact
        }
        let pots = o.potted.filter { $0.ball != 0 && $0.ball != 8 }
        if foul == nil && wasBreak && blackball && o.potted.isEmpty && o.crossed.count < 2 { foul = .weakBreak }
        if foul == nil && blackball && !wasBreak && !wasFree, let mine, !pots.isEmpty,
           !pots.contains(where: { mine.contains($0.ball) }) {
            foul = .wrongPot
        }

        // MARK: The black
        if gone.contains(8) {
            if wasBreak {
                respot(8, at: spec.footSpot)
                report.notices.append(.respottedBlack)
                if strict && !blackball && (foul == nil || o.pocket(of: 8) != nil || config.eightRules == .portuguese) { decision = .blackOnBreak }
            } else {
                var wins = foul == nil && onBlack
                if wins, let pocket = o.pocket(of: 8) {
                    if needsBlackCall, let called = shot.calledPocket, called != pocket {
                        wins = false
                        report.notices.append(.blackWrongPocket)
                    }
                    if let required = requiredBlackPocket(p), required != pocket {
                        wins = false
                        report.notices.append(.blackWrongPocket)
                    }
                } else if foul == nil {
                    report.notices.append(.blackTooSoon)
                }
                report.foul = foul
                if let foul { report.notices.insert(.foul(foul, points: 0), at: 0) }
                if wins { run += 1 }
                endFrame(wins ? p : q, &report)
                return report
            }
        }

        // MARK: Groups
        let asCalled: Bool
        if callsEveryShot && !wasBreak {
            asCalled = isAsCalled(shot, o, pots)
        } else {
            asCalled = true
        }
        if foul == nil && !wasBreak && groups[p] == nil && asCalled {
            let chosen = (callsEveryShot ? pots.first { $0.ball == shot.calledBall ?? o.firstContact } : nil) ?? pots.first
            if let chosen, let g = BallGroup.of(chosen.ball) {
                groups[p] = g
                groups[q] = g.other
                report.notices.append(.groups(player: p, g))
            }
        }
        for pot in pots {
            if let g = BallGroup.of(pot.ball), let owner = groups.firstIndex(of: g) { lastPocket[owner] = pot.pocket }
        }

        // MARK: Turn
        if let foul {
            report.foul = foul
            report.notices.insert(.foul(foul, points: 0), at: 0)
            passTurn()
            if blackball {
                visits = 2
                freeShot = true
                report.notices.append(.freeShot)
                if o.cuePotted || o.off.contains(0) { inHand = .baulk }
            } else if strict && wasBreak {
                // Behind the line, or from where it stopped if it is still on the table.
                inHand = .baulk
                mustCrossLine = true
                report.notices.append(.ballInHand)
            } else if strict {
                inHand = .anywhere
                report.notices.append(.ballInHand)
            } else if config.house.penalty == .ballInHand {
                inHand = .anywhere
                report.notices.append(.ballInHand)
            } else {
                visits = 2
                report.notices.append(.twoShots)
                if o.cuePotted || o.off.contains(0) { inHand = .baulk }
            }
            if inHand != .no { bringCueBack() }
            return report
        }

        if wasBreak && strict && !blackball && o.potted.isEmpty && o.railed.count < 4 {
            passTurn()
            decision = .weakBreak
            report.notices.append(.weakBreak)
            return report
        }

        let own = pots.filter { pot in groups[p].map { $0.contains(pot.ball) } ?? true }
        let good = wasBreak ? !o.potted.isEmpty : (!own.isEmpty && asCalled)
        if !pots.isEmpty && !asCalled { report.notices.append(.notAsCalled) }
        if wasFree {
            // The free shot is spent; the normal visit follows whatever happened.
            visits = 1
            report.keepsTurn = true
            run += own.count
        } else if good {
            report.keepsTurn = true
            run += wasBreak ? pots.count : own.count
        } else if visits > 1 {
            visits -= 1
            report.keepsTurn = true
            run = 0
        } else {
            passTurn()
        }
        if report.keepsTurn && isOnBlack(p) && !onBlack { report.notices.append(.onBlack) }
        return report
    }

    private var needsBlackCall: Bool {
        guard config.mode == .eightBall else { return false }
        return config.eightRules != .cafe || config.house.black == .called
    }

    private var callsEveryShot: Bool {
        guard config.mode == .eightBall else { return false }
        return config.eightRules == .portuguese || (config.eightRules == .international && config.callShots)
    }

    /// Puts a ball back on `spot`, or as close behind it as it fits.
    mutating func respot(_ id: Int, at spot: Vec) {
        balls.removeAll { $0.id == id }
        let w = world()
        let step = 0.001
        for direction in [1.0, -1.0] {
            var p = spot
            while abs(p.x) < spec.halfLength - spec.ballRadius {
                if w.isFree(p) {
                    balls.append(Spot(id: id, pos: p))
                    return
                }
                p.x += step * direction
            }
        }
        balls.append(Spot(id: id, pos: spot))
    }
}
