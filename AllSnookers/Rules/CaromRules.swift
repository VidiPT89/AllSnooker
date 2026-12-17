import Foundation

extension Game {
    mutating func playCarom(_ shot: Shot, _ o: ShotOutcome, before: [Spot]) -> ShotReport {
        var report = ShotReport()
        let p = turn
        isBreak = false
        if !o.off.isEmpty {
            report.foul = .offTable
            report.notices.append(.foul(.offTable, points: 0))
            for id in o.off {
                balls.removeAll { $0.id == id }
                let home = Racks.make(config, frame: frameNumber).first { $0.id == id }!.pos
                respot(id, at: home)
            }
            balls.sort { $0.id < $1.id }
            innings[p] += 1
            passTurn()
            return report
        }
        let both = o.touched.count == 2
        let scored = both && (config.carom == .free || o.cushionsBeforeSecond >= 3)
        if scored {
            points[p] += 1
            run += 1
            report.points = 1
            report.keepsTurn = true
            if points[p] >= config.caromTarget {
                innings[p] += 1
                endFrame(p, &report)
            }
        } else {
            innings[p] += 1
            passTurn()
        }
        return report
    }
}
