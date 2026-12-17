import Foundation

enum Snooker {
    /// Reds are 1 to 15; the colours follow, from yellow (2 points) to black (7).
    static func isRed(_ id: Int) -> Bool { (1...15).contains(id) }
    static func ball(value: Int) -> Int { value + 14 }
    static func value(_ id: Int) -> Int { isRed(id) ? 1 : id - 14 }
}

extension Game {
    var redsLeft: Int { balls.filter { Snooker.isRed($0.id) }.count }

    /// Points still on the table for the player who plays now.
    var pointsLeft: Int {
        let colours = balls.map(\.id).filter { $0 >= 16 }.map(Snooker.value)
        switch on {
        case .red: return redsLeft * 8 + 27
        case .colour: return 7 + redsLeft * 8 + 27
        case .sequence(let v): return colours.filter { $0 >= v }.reduce(0, +)
        }
    }

    private var onValue: Int {
        switch on {
        case .red: return 1
        case .colour: return 0
        case .sequence(let v): return v
        }
    }

    mutating func playSnooker(_ shot: Shot, _ o: ShotOutcome, before: [Spot]) -> ShotReport {
        var report = ShotReport()
        let p = turn, q = other
        let wasOn = on
        let wasFree = freeBall
        isBreak = false
        freeBall = false
        offender = nil

        let first = o.firstContact
        let nominated: Int? = {
            switch wasOn {
            case .colour: return shot.nominated ?? first
            default: return wasFree ? (shot.nominated ?? first) : nil
            }
        }()
        let onIDs: Set<Int> = {
            let ids = before.map(\.id).filter { $0 != 0 }
            if wasOn == .colour { return nominated.map { [$0] } ?? [] }
            var set = Set(snookerOn(ids, wasOn))
            if wasFree, let nominated { set.insert(nominated) }
            return set
        }()

        // MARK: Fouls
        var foul: FoulKind?
        var worth = 4
        func charge(_ kind: FoulKind, _ id: Int?) {
            foul = foul ?? kind
            if let id, id != 0 { worth = max(worth, Snooker.value(id)) }
        }
        if o.cuePotted { charge(.cuePotted, nil) }
        for id in o.off { charge(.offTable, id) }
        if let first {
            if !onIDs.contains(first) { charge(.wrongBall, first) }
        } else {
            charge(.noContact, nil)
        }
        for pot in o.potted where pot.ball != 0 && !onIDs.contains(pot.ball) { charge(.wrongPot, pot.ball) }
        if foul != nil {
            switch wasOn {
            case .colour: worth = max(worth, nominated.map(Snooker.value) ?? 4)
            case .sequence(let v): worth = max(worth, v)
            case .red: break
            }
        }

        let pottedIDs = o.potted.map(\.ball).filter { $0 != 0 }
        let lostColours = (pottedIDs + o.off).filter { $0 >= 16 }

        if let foul {
            report.foul = foul
            report.points = worth
            points[q] += worth
            report.notices.append(.foul(foul, points: worth))
            run = 0
            lostColours.sorted(by: >).forEach { respotColour($0) }
            if case .sequence(7) = wasOn {
                finishSnookerFrame(&report)
                return report
            }
            advanceAfterMiss(wasOn)
            let missed = first == nil || !onIDs.contains(first!)
            let needed = abs(points[0] - points[1]) > pointsLeft
            let couldSee = !Sight.isSnookered(before, cue: 0, on: Array(onIDs.isEmpty ? Set(snookerOn(before.map(\.id).filter { $0 != 0 }, wasOn)) : onIDs), table: table)
            let isMiss = missed && !needed && !o.cuePotted && (couldSee || missCount == 0) && missCount < 2
            turn = q
            visits = 1
            offender = p
            if o.cuePotted || o.off.contains(0) {
                inHand = .baulk
                bringCueBack()
            } else if Sight.isSnookered(balls, cue: 0, on: snookerOn(balls.map(\.id).filter { $0 != 0 }), table: table) {
                freeBall = true
                report.notices.append(.freeBall)
            }
            if isMiss {
                missCount += 1
                previous = before
                previousOn = wasOn
                decision = .miss
                report.notices.append(.miss)
            } else {
                missCount = 0
                decision = .foul
            }
            return report
        }
        missCount = 0

        // MARK: Pots
        guard !pottedIDs.isEmpty else {
            advanceAfterMiss(wasOn)
            passTurn()
            return report
        }
        var gained = 0
        for id in pottedIDs {
            if wasFree && id == nominated && !snookerOn([id], wasOn).contains(id) {
                gained += onValueFor(wasOn)
            } else {
                gained += Snooker.value(id)
            }
        }
        points[p] += gained
        run += gained
        report.points = gained
        report.keepsTurn = true

        switch wasOn {
        case .red:
            lostColours.forEach { respotColour($0) }
            on = .colour
        case .colour:
            lostColours.forEach { respotColour($0) }
            on = redsLeft > 0 ? .red : .sequence(2)
        case .sequence(let v):
            for id in lostColours where id != Snooker.ball(value: v) { respotColour(id) }
            if pottedIDs.contains(Snooker.ball(value: v)) {
                if v == 7 {
                    finishSnookerFrame(&report)
                    return report
                }
                on = .sequence(v + 1)
            }
        }
        return report
    }

    private func onValueFor(_ on: SnookerOn) -> Int {
        switch on {
        case .red, .colour: return 1
        case .sequence(let v): return v
        }
    }

    private func snookerOn(_ ids: [Int], _ on: SnookerOn) -> [Int] {
        var copy = self
        copy.on = on
        return copy.snookerOn(ids)
    }

    /// The ball on for whoever comes next when nothing was potted.
    private mutating func advanceAfterMiss(_ wasOn: SnookerOn) {
        if case .sequence = wasOn { return }
        on = redsLeft > 0 ? .red : .sequence(2)
    }

    private mutating func finishSnookerFrame(_ report: inout ShotReport) {
        if points[0] == points[1] {
            // A tie: the black goes back on its spot and one shot decides.
            respotColour(Snooker.ball(value: 7))
            blackDecider = true
            on = .sequence(7)
            var rng = SeededRandom(seed: config.seed &+ UInt64(points[0]) &* 31 &+ UInt64(frameNumber))
            turn = rng.int(2)
            visits = 1
            run = 0
            inHand = .baulk
            balls.removeAll { $0.id == 0 }
            bringCueBack()
            report.keepsTurn = false
            report.notices.append(.respottedBlack)
            return
        }
        endFrame(points[0] > points[1] ? 0 : 1, &report)
    }

    /// A colour goes to its own spot, else to the highest free one, else as close as it fits.
    mutating func respotColour(_ id: Int) {
        balls.removeAll { $0.id == id }
        let w = world()
        let own = spec.colourSpot(Snooker.value(id))
        if w.isFree(own) {
            balls.append(Spot(id: id, pos: own))
            return
        }
        for v in stride(from: 7, through: 2, by: -1) where w.isFree(spec.colourSpot(v)) {
            balls.append(Spot(id: id, pos: spec.colourSpot(v)))
            return
        }
        respot(id, at: own)
    }
}

/// Straight lines between balls.
enum Sight {
    /// Whether no ball on can be hit on both of its edges by a straight shot.
    static func isSnookered(_ balls: [Game.Spot], cue: Int, on: [Int], table: TableKind) -> Bool {
        guard !on.isEmpty, let c = balls.first(where: { $0.id == cue })?.pos else { return false }
        let r = TableSpec.of(table).ballRadius
        let blockers = balls.filter { $0.id != cue && !on.contains($0.id) }.map(\.pos)
        for id in on {
            guard let target = balls.first(where: { $0.id == id })?.pos else { continue }
            let d = (target - c).unit
            let edges = [d.perp * (2 * r * 0.985), -d.perp * (2 * r * 0.985)]
            let free = edges.allSatisfy { edge in
                !blockers.contains { $0.distance(toSegment: c, target + edge) < 2 * r - 0.0005 }
            }
            if free { return false }
        }
        return true
    }
}
