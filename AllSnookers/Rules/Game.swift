import Foundation

enum BallGroup: String, Codable {
    /// Solids or reds (1 to 7), stripes or yellows (9 to 15).
    case low, high
    var other: BallGroup { self == .low ? .high : .low }
    func contains(_ ball: Int) -> Bool { self == .low ? (1...7).contains(ball) : (9...15).contains(ball) }
    static func of(_ ball: Int) -> BallGroup? {
        if (1...7).contains(ball) { return .low }
        return (9...15).contains(ball) ? .high : nil
    }
}

enum FoulKind: String, Codable, CaseIterable {
    case cuePotted, offTable, noContact, wrongBall, noCushion, weakBreak, wrongPot, behindLine
}

/// Where the cue ball may be placed before the shot.
enum InHand: String, Codable { case no, baulk, anywhere }

enum DecisionKind: String, Codable {
    /// After a push out: play from here or hand it back.
    case push
    /// After a foul in snooker: play, or make the other play again.
    case foul
    /// The same, when a miss was called: the balls can also go back.
    case miss
    /// After a break that was too soft: accept the table, or rack again for one or the other.
    case weakBreak
    /// The black dropped on the break: play on with it re-spotted, or rack and break again.
    case blackOnBreak
    /// 10-Ball: a ball dropped that was not the one called. The other player says who goes on.
    case notCalled
}

enum DecisionChoice: String, Codable { case play, passBack, replace }

struct Shot: Codable, Equatable {
    var stroke: Stroke
    var calledBall: Int?
    var calledPocket: Int?
    /// Snooker: the colour, or the free ball, the player goes for.
    var nominated: Int?
    var isPush = false
}

struct PlayerStats: Codable, Equatable {
    var shots = 0
    var pots = 0
    var potShots = 0
    var fouls = 0
    /// Points in snooker and carom, balls elsewhere.
    var bestRun = 0
    var accuracy: Double { shots == 0 ? 0 : Double(potShots) / Double(shots) }
}

enum Notice: Codable, Equatable {
    case foul(FoulKind, points: Int)
    case groups(player: Int, BallGroup)
    case twoShots
    case freeShot
    case freeBall
    case miss
    case ballInHand
    case respottedBlack
    case threeFouls
    case warnTwoFouls
    case blackTooSoon
    case blackWrongPocket
    case pushOut
    case notAsCalled
    case weakBreak
    case respottedTen
    case onBlack
}

struct ShotReport: Equatable {
    var notices: [Notice] = []
    var foul: FoulKind?
    var potted: [Pot] = []
    var points = 0
    var keepsTurn = false
    var frameWinner: Int?
    var matchWinner: Int?
}

enum SnookerOn: Codable, Equatable {
    case red
    case colour
    /// The colours in order, from 2 to 7.
    case sequence(Int)
}

/// A whole match, rules included. It never touches the interface: it receives what happened
/// on the table and says what it means.
struct Game: Codable, Equatable {
    struct Spot: Codable, Equatable {
        var id: Int
        var pos: Vec
    }

    var config: MatchConfig
    var balls: [Spot] = []
    var turn = 0
    var breaker = 0
    var isBreak = true
    var inHand = InHand.baulk
    var decision: DecisionKind?
    var frames = [0, 0]
    var frameNumber = 1
    var frameWinner: Int?
    var matchWinner: Int?
    var points = [0, 0]
    var stats = [PlayerStats(), PlayerStats()]
    /// Pots or points in the visit being played.
    var run = 0

    // 8-Ball and Blackball
    var groups: [BallGroup?] = [nil, nil]
    /// Shots the player has before the turn passes.
    var visits = 1
    var freeShot = false
    var lastPocket: [Int?] = [nil, nil]

    /// Times this frame was racked again, so that the new rack is not the same.
    var reracks = 0
    /// Ball in hand after a foul on the break: the white has to cross the line before it touches a ball.
    var mustCrossLine = false

    // 9-Ball and 10-Ball
    var foulsInRow = [0, 0]
    var pushAvailable = false

    // Snooker
    var on = SnookerOn.red
    var freeBall = false
    var offender: Int?
    var previous: [Spot]?
    var previousOn: SnookerOn?
    var missCount = 0
    var blackDecider = false

    // Carom
    var innings = [0, 0]

    init(_ config: MatchConfig, firstPlayer: Int? = nil) {
        self.config = config
        var rng = SeededRandom(seed: config.seed)
        breaker = firstPlayer ?? rng.int(2)
        rack()
    }

    var table: TableKind { config.table }
    var spec: TableSpec { .of(table) }
    var other: Int { 1 - turn }
    var isOver: Bool { matchWinner != nil }

    /// The cue ball: in carom each player has one.
    var cueBall: Int { config.mode == .carom ? turn : 0 }

    func world() -> World {
        World(table: table, balls: balls.map { Ball(id: $0.id, pos: $0.pos) }, cloth: config.cloth)
    }

    func has(_ id: Int) -> Bool { balls.contains { $0.id == id } }
    func position(of id: Int) -> Vec? { balls.first { $0.id == id }?.pos }

    // MARK: Frames

    mutating func rack() {
        balls = Racks.make(config, frame: frameNumber + 1000 * reracks)
        turn = breaker
        isBreak = true
        inHand = config.mode == .carom ? .no : .baulk
        decision = nil
        frameWinner = nil
        points = [0, 0]
        run = 0
        groups = [nil, nil]
        visits = 1
        freeShot = false
        lastPocket = [nil, nil]
        mustCrossLine = false
        foulsInRow = [0, 0]
        pushAvailable = false
        on = .red
        freeBall = false
        offender = nil
        previous = nil
        previousOn = nil
        missCount = 0
        blackDecider = false
        innings = [0, 0]
    }

    mutating func nextFrame() {
        guard frameWinner != nil, matchWinner == nil else { return }
        frameNumber += 1
        breaker = 1 - breaker
        reracks = 0
        rack()
    }

    /// The same frame from the start, broken by `player`. Whose turn it is to open the next one does not change.
    private mutating func rackAgain(for player: Int) {
        reracks += 1
        rack()
        turn = player
    }

    mutating func concede(_ player: Int) -> ShotReport {
        var report = ShotReport()
        // Conceding gives up the whole match.
        frameWinner = 1 - player
        matchWinner = 1 - player
        report.frameWinner = frameWinner
        report.matchWinner = matchWinner
        return report
    }

    mutating func endFrame(_ winner: Int, _ report: inout ShotReport) {
        frameWinner = winner
        frames[winner] += 1
        report.frameWinner = winner
        report.keepsTurn = false
        inHand = .no
        decision = nil
        if frames[winner] >= config.framesToWin {
            matchWinner = winner
            report.matchWinner = winner
        }
    }

    // MARK: Play

    /// Applies a finished shot. `world` holds the balls where they stopped.
    mutating func play(_ shot: Shot, outcome: ShotOutcome, world: World) -> ShotReport {
        guard frameWinner == nil, decision == nil else { return ShotReport() }
        let before = balls
        let player = turn
        balls = world.balls.filter { $0.state == .table }.map { Spot(id: $0.id, pos: $0.pos) }
        inHand = .no
        stats[player].shots += 1
        var report: ShotReport
        switch config.mode {
        case .eightBall, .blackball: report = playGroups(shot, outcome, before: before)
        case .nineBall, .tenBall: report = playRotation(shot, outcome)
        case .snooker: report = playSnooker(shot, outcome, before: before)
        case .carom: report = playCarom(outcome)
        }
        report.potted = outcome.potted
        let pots = outcome.potted.filter { $0.ball != cueOf(player) }.count
        // A ball that dropped without counting is not a pot.
        let counts = report.keepsTurn || report.points > 0 || report.frameWinner == player
        if report.foul == nil && pots > 0 && counts {
            stats[player].pots += pots
            stats[player].potShots += 1
        } else if report.foul == nil && config.mode == .carom && report.points > 0 {
            stats[player].potShots += 1
        }
        if report.foul != nil { stats[player].fouls += 1 }
        stats[player].bestRun = max(stats[player].bestRun, run)
        if turn != player || report.frameWinner != nil { run = 0 }
        return report
    }

    private func cueOf(_ player: Int) -> Int { config.mode == .carom ? player : 0 }

    /// Simulates a shot and applies it. The scene does the same, step by step.
    mutating func simulate(_ shot: Shot) -> (ShotReport, ShotOutcome) {
        var w = world()
        let cue = cueBall
        w.strike(cue, shot.stroke)
        w.settle()
        let outcome = ShotOutcome(cue: cue, events: w.events, final: w)
        return (play(shot, outcome: outcome, world: w), outcome)
    }

    mutating func passTurn() {
        turn = 1 - turn
        visits = 1
        freeShot = false
    }

    // MARK: Cue ball in hand

    /// Whether the cue ball may go to `p`.
    func canPlace(_ p: Vec) -> Bool {
        guard inHand != .no else { return false }
        if inHand == .baulk {
            if config.mode == .snooker {
                guard p.x <= spec.baulkX + 1e-9, p.distance(to: Vec(spec.baulkX, 0)) <= spec.dRadius + 1e-9 else { return false }
            } else if p.x > spec.baulkX + 1e-9 {
                return false
            }
        }
        return world().isFree(p, ignoring: [0])
    }

    /// The closest valid point to `p`.
    func nearestPlacement(to p: Vec) -> Vec {
        if canPlace(p) { return p }
        var best = p
        var bestDistance = Double.infinity
        let step = spec.ballRadius * 0.4
        for ring in 1...160 {
            let radius = step * Double(ring)
            if radius > bestDistance { break }
            for k in 0..<36 {
                let q = p + Vec(angle: Double(k) * .pi / 18, length: radius)
                if canPlace(q) && radius < bestDistance {
                    best = q
                    bestDistance = radius
                }
            }
        }
        if bestDistance.isInfinite {
            // A long way off: look from the middle of the area that is allowed.
            let home = Vec(inHand == .baulk ? spec.baulkX - (config.mode == .snooker ? 0.1 : 0) : 0, 0)
            return canPlace(home) || p == home ? home : nearestPlacement(to: home)
        }
        return best
    }

    mutating func place(_ p: Vec) {
        let q = nearestPlacement(to: p)
        balls.removeAll { $0.id == 0 }
        balls.insert(Spot(id: 0, pos: q), at: 0)
    }

    /// After a foul that leaves the cue ball in hand, puts it back on the table to start from.
    mutating func bringCueBack() {
        if !has(0) {
            let w = world()
            var p = Vec(spec.baulkX - (config.mode == .snooker ? 0.12 : 0.02), 0)
            if !w.isFree(p) { p = nearestPlacement(to: p) }
            place(p)
        }
    }

    // MARK: Balls on

    /// The balls the player may hit first.
    func legalTargets() -> [Int] {
        let ids = balls.map(\.id).filter { $0 != 0 }
        switch config.mode {
        case .eightBall, .blackball:
            if isBreak { return ids }
            if mustCrossLine, let cue = position(of: 0), cue.x <= spec.baulkX + 1e-9 {
                let past = ids.filter { id in id != 8 && position(of: id)!.x > spec.baulkX }
                if !past.isEmpty { return past }
            }
            guard let group = groups[turn] else { return ids.filter { $0 != 8 || freeShot } }
            let mine = ids.filter { group.contains($0) }
            if freeShot { return ids.filter { $0 != 8 || mine.isEmpty } }
            return mine.isEmpty ? ids.filter { $0 == 8 } : mine
        case .nineBall, .tenBall:
            return ids.min().map { [$0] } ?? []
        case .snooker:
            if freeBall { return ids }
            return snookerOn(ids)
        case .carom:
            return balls.map(\.id).filter { $0 != turn }
        }
    }

    func snookerOn(_ ids: [Int]) -> [Int] {
        switch on {
        case .red: return ids.filter(Snooker.isRed)
        case .colour: return ids.filter { !Snooker.isRed($0) }
        case .sequence(let v): return ids.filter { $0 == Snooker.ball(value: v) }
        }
    }

    /// Whether the player has nothing left but the black.
    func isOnBlack(_ player: Int) -> Bool {
        guard let g = groups[player] else { return false }
        return !balls.contains { g.contains($0.id) }
    }

    /// The pocket the rules demand for the black, when they do.
    func requiredBlackPocket(_ player: Int) -> Int? {
        guard config.mode == .eightBall, config.eightRules == .cafe, config.house.black == .opposite,
              let last = lastPocket[player] else { return nil }
        return TableGeometry.opposite(last)
    }

    /// Whether the player has to name a pocket for the next shot.
    var needsCall: Bool {
        guard !isBreak else { return false }
        if config.mode == .tenBall { return true }
        guard config.mode == .eightBall else { return false }
        switch config.eightRules {
        case .portuguese: return true
        case .international: return config.callShots || isOnBlack(turn)
        case .cafe: return isOnBlack(turn) && config.house.black == .called
        }
    }

    /// Whether one of `pots` is what the player called. With nothing called, the ball hit first is taken as the obvious one.
    func isAsCalled(_ shot: Shot, _ o: ShotOutcome, _ pots: [Pot]) -> Bool {
        guard let pocket = shot.calledPocket else { return pots.contains { $0.ball == o.firstContact } }
        return pots.contains { $0.ball == shot.calledBall && $0.pocket == pocket }
    }

    // MARK: Decisions

    mutating func decide(_ choice: DecisionChoice) {
        guard let kind = decision else { return }
        decision = nil
        switch (kind, choice) {
        case (.push, .passBack), (.notCalled, .passBack):
            passTurn()
        case (.weakBreak, .passBack):
            rackAgain(for: other)
        case (.weakBreak, .replace), (.blackOnBreak, .replace):
            rackAgain(for: turn)
        case (.foul, .passBack), (.miss, .passBack):
            freeBall = false
            passTurn()
        case (.miss, .replace):
            if let previous {
                balls = previous
                on = previousOn ?? on
                inHand = .no
                freeBall = false
                passTurn()
            }
        default:
            break
        }
        if choice != .replace { missCount = 0 }
    }
}
