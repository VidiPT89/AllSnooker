import Foundation

extension Game {
    mutating func playNine(_ shot: Shot, _ o: ShotOutcome) -> ShotReport {
        var report = ShotReport()
        let p = turn, q = other
        let wasBreak = isBreak
        let push = shot.isPush && pushAvailable
        isBreak = false
        pushAvailable = false

        let gone = o.potted.map(\.ball) + o.off
        let lowest = (balls.map(\.id) + gone).filter { $0 != 0 }.min() ?? 9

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

        if gone.contains(9) {
            if foul == nil && !push {
                run += o.potted.count
                foulsInRow[p] = 0
                endFrame(p, &report)
                return report
            }
            respot(9, at: spec.footSpot)
        }

        if let foul {
            report.foul = foul
            report.notices.append(.foul(foul, points: 0))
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
            if wasBreak { pushAvailable = config.pushOut }
            return report
        }

        foulsInRow[p] = 0
        if push {
            passTurn()
            decision = .push
            report.notices.append(.pushOut)
            return report
        }
        if !o.potted.isEmpty {
            run += o.potted.count
            report.keepsTurn = true
        } else {
            passTurn()
        }
        if wasBreak { pushAvailable = config.pushOut }
        return report
    }
}
