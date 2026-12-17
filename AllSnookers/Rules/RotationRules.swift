import Foundation

/// 9-Ball and 10-Ball: the lowest ball always comes first.
extension Game {
    mutating func playRotation(_ shot: Shot, _ o: ShotOutcome) -> ShotReport {
        var report = ShotReport()
        let p = turn, q = other
        let ten = config.mode == .tenBall
        let last = ten ? 10 : 9
        let wasBreak = isBreak
        let push = shot.isPush && pushAvailable
        isBreak = false
        pushAvailable = false

        let gone = o.potted.map(\.ball) + o.off
        let lowest = (balls.map(\.id) + gone).filter { $0 != 0 }.min() ?? last

        var foul: FoulKind?
        if o.cuePotted {
            foul = .cuePotted
        } else if !o.off.isEmpty {
            foul = .offTable
        } else if !push {
            if let first = o.firstContact {
                if first != lowest {
                    foul = .wrongBall
                } else if wasBreak {
                    if o.potted.isEmpty && o.railed.count < 4 { foul = .weakBreak }
                } else if !o.railAfterContact && o.potted.isEmpty {
                    foul = .noCushion
                }
            } else {
                foul = .noContact
            }
        }

        let asCalled = !ten || wasBreak || isAsCalled(shot, o, o.potted)
        if gone.contains(last) {
            // The 9 wins on any legal shot. The 10 has to be called and be the only ball left.
            if foul == nil && !push && asCalled && (!ten || lowest == 10) {
                run += o.potted.count
                foulsInRow[p] = 0
                endFrame(p, &report)
                return report
            }
            respot(last, at: spec.footSpot)
            if ten { report.notices.append(.respottedTen) }
        }

        if let foul {
            report.foul = foul
            report.notices.insert(.foul(foul, points: 0), at: 0)
            foulsInRow[p] += 1
            if foulsInRow[p] >= 3 {
                report.notices.append(.threeFouls)
                endFrame(q, &report)
                return report
            }
            if foulsInRow[p] == 2 { report.notices.append(.warnTwoFouls) }
            passTurn()
            inHand = .anywhere
            report.notices.append(.ballInHand)
            bringCueBack()
            return report
        }

        foulsInRow[p] = 0
        if push {
            passTurn()
            decision = .push
            report.notices.append(.pushOut)
            return report
        }
        if !o.potted.isEmpty && !asCalled {
            passTurn()
            decision = .notCalled
            report.notices.insert(.notAsCalled, at: 0)
        } else if !o.potted.isEmpty {
            run += o.potted.count
            report.keepsTurn = true
        } else {
            passTurn()
        }
        if wasBreak { pushAvailable = config.pushOut }
        return report
    }
}
