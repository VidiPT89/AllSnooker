import Foundation

/// A rival of the app. It plays with the same rules and the same physics as the player:
/// it tries shots on a copy of the table, picks one and then its hand adds an honest error.
struct Rival: Equatable {
    let id: RivalID
    let level: RivalLevel

    struct Plan: Equatable {
        var placement: Vec?
        var shot: Shot
        /// What it meant to do, before the error of the hand.
        var intended: Stroke
    }

    // MARK: Temper

    /// What a failed pot costs in its head: low for who goes for everything.
    private var caution: Double {
        switch id {
        case .faisca: return 5
        case .muralha: return 95
        case .tabelas: return 40
        case .mestre: return 45
        }
    }

    private var safetyTaste: Double {
        switch id {
        case .faisca: return -45
        case .muralha: return 45
        case .tabelas, .mestre: return 0
        }
    }

    private var bankTaste: Double { id == .tabelas ? 45 : 0 }

    // MARK: Hand

    /// Error of the aim, in radians.
    func aimError(_ mode: GameMode) -> Double {
        let base: Double
        switch level {
        case .beginner: base = 0.0150
        case .cafe: base = 0.0058
        case .champion: base = 0.0018
        }
        switch mode {
        case .snooker: return base * 0.55
        case .blackball: return base * 0.85
        case .carom: return base * (level == .beginner ? 1 : 2.4)
        default: return base
        }
    }

    private var speedError: Double {
        switch level {
        case .beginner: return 0.14
        case .cafe: return 0.07
        case .champion: return 0.025
        }
    }

    private var speeds: [Double] {
        switch level {
        case .beginner: return [2.0, 3.2]
        case .cafe: return [1.5, 2.4, 3.6]
        case .champion: return [1.1, 1.7, 2.6, 3.8]
        }
    }

    private var spins: [(Double, Double)] {
        switch level {
        case .beginner: return [(0, 0)]
        case .cafe: return [(0, 0), (0.3, 0), (-0.3, 0)]
        case .champion: return [(0, 0), (0.4, 0), (-0.42, 0), (0.1, 0.35), (0.1, -0.35)]
        }
    }

    private var linesToTry: Int {
        switch level {
        case .beginner: return 2
        case .cafe: return 4
        case .champion: return 6
        }
    }

    // MARK: Decisions

    func decide(_ game: Game) -> DecisionChoice {
        guard let kind = game.decision else { return .play }
        var open = game
        open.decision = nil
        let sigma = aimError(game.config.mode)
        let chance: Double
        if open.inHand != .no {
            chance = 0.6
        } else if let cue = open.position(of: 0) {
            chance = ShotFinder.bestChance(open.world(), cue: cue, targets: open.legalTargets(), sigma: sigma)
        } else {
            chance = 0
        }
        switch kind {
        case .push, .notCalled: return chance > 0.42 ? .play : .passBack
        case .weakBreak: return chance > 0.2 || level == .beginner ? .play : .replace
        case .blackOnBreak: return .play
        case .foul: return chance > 0.2 || open.freeBall || level == .beginner ? .play : .passBack
        case .miss:
            if chance > 0.35 || open.freeBall { return .play }
            return level == .beginner ? .play : .replace
        }
    }

    // MARK: Planning

    func plan(_ game: Game, seed: UInt64) -> Plan {
        var rng = SeededRandom(seed: seed)
        if game.config.mode == .carom { return planCarom(game, &rng) }
        if game.isBreak && game.config.mode != .snooker { return planBreak(game, &rng) }

        var best: (score: Double, placement: Vec?, shot: Shot)?
        func offer(_ score: Double, _ placement: Vec?, _ shot: Shot) {
            if best == nil || score > best!.score { best = (score, placement, shot) }
        }

        let placements: [Vec?] = game.inHand == .no ? [nil] : goodPlacements(game)
        for placement in placements {
            var g = game
            if let placement { g.place(placement) }
            guard let cue = g.position(of: 0) else { continue }
            searchPots(g, cue: cue) { score, shot in offer(score, placement, shot) }
        }
        if best == nil || best!.score < 62 || safetyTaste > 0 {
            var g = game
            let placement = placements.first ?? nil
            if let placement { g.place(placement) }
            searchSafeties(g, &rng) { score, shot in offer(score, placement, shot) }
        }
        guard let choice = best else { return lastResort(game, &rng) }
        return finish(choice.shot, placement: choice.placement, mode: game.config.mode, &rng)
    }

    private func finish(_ shot: Shot, placement: Vec?, mode: GameMode, _ rng: inout SeededRandom) -> Plan {
        var real = shot
        real.stroke.angle += rng.gaussian() * aimError(mode)
        real.stroke.speed *= max(0.5, 1 + rng.gaussian() * speedError)
        real.stroke.speed = min(real.stroke.speed, Power.maximum(mode, isBreak: true))
        return Plan(placement: placement, shot: real, intended: shot.stroke)
    }

    private func worth(_ game: Game, me: Int, report: ShotReport) -> Double {
        if let winner = report.frameWinner { return winner == me ? 1000 : -1000 }
        let sigma = aimError(game.config.mode)
        var after = game
        after.decision = nil
        let w = after.world()
        let chance: Double
        if after.inHand != .no {
            chance = 0.85
        } else if let cue = after.position(of: 0) {
            chance = ShotFinder.bestChance(w, cue: cue, targets: after.legalTargets(), sigma: sigma)
        } else {
            chance = 0
        }
        if report.foul != nil { return -150 - Double(report.points) * 6 - 60 * chance }
        let value = game.config.mode == .snooker ? Double(report.points) * 5 : 0
        return after.turn == me ? 100 + 70 * chance + value : -85 * chance
    }

    private func searchPots(_ game: Game, cue: Vec, _ offer: (Double, Shot) -> Void) {
        let world = game.world()
        let sigma = aimError(game.config.mode)
        let targets = game.legalTargets()
        var lines = ShotFinder.direct(world, cue: cue, targets: targets)
        if level != .beginner { lines += ShotFinder.banks(world, cue: cue, targets: targets) }
        if game.isOnBlack(game.turn), let pocket = game.requiredBlackPocket(game.turn) {
            lines = lines.filter { $0.target != 8 || $0.pocket == pocket }
        }
        func rough(_ l: PotLine) -> Double {
            let value = game.config.mode == .snooker ? Double(Snooker.value(l.target)) * 0.04 : 0
            return ShotFinder.chance(l, in: world, sigma: sigma) + value + (l.banked ? bankTaste / 150 : 0)
        }
        let ranked = lines.map { ($0, rough($0)) }.sorted { $0.1 > $1.1 }.prefix(linesToTry)
        for (line, _) in ranked {
            let chance = ShotFinder.chance(line, in: world, sigma: sigma)
            if chance < 0.05 { continue }
            for speed in speeds {
                if speed < 0.75 * (2 * 0.1 * (line.targetDistance * 1.2 + line.cueDistance)).squareRoot() { continue }
                for (up, across) in spins {
                    guard let (stroke, after) = ShotFinder.tune(world, line: line, speed: speed, up: up, across: across) else { continue }
                    var shot = Shot(stroke: stroke)
                    shot.calledBall = line.target
                    shot.calledPocket = line.pocket
                    shot.nominated = line.target
                    var g = game
                    let outcome = ShotOutcome(cue: 0, events: after.events, final: after)
                    let report = g.play(shot, outcome: outcome, world: after)
                    let success = worth(g, me: game.turn, report: report)
                    // A faster ball is less forgiving at the jaws.
                    let real = chance * (1 - 0.025 * max(0, speed - 2))
                    offer(real * success - (1 - real) * caution + (line.banked ? bankTaste * chance : 0), shot)
                }
            }
        }
    }

    private func searchSafeties(_ game: Game, _ rng: inout SeededRandom, _ offer: (Double, Shot) -> Void) {
        guard let cue = game.position(of: 0) else { return }
        let world = game.world()
        let r = world.radius
        let targets = game.legalTargets()
            .sorted { world.ball($0)!.pos.distance(to: cue) < world.ball($1)!.pos.distance(to: cue) }
        var tries: [(Double, Int?)] = []
        let cuts: [Double] = level == .champion ? [-0.94, -0.8, -0.5, 0, 0.5, 0.8, 0.94] : level == .cafe ? [-0.8, 0, 0.8] : [-0.4, 0.4]
        for id in targets.prefix(level == .champion ? 7 : 4) {
            let to = world.ball(id)!.pos - cue
            for c in cuts {
                let aim = to + to.unit.perp * (2 * r * c)
                guard world.isClear(from: cue, to: cue + aim * max(0, 1 - 2 * r / aim.length), ignoring: [0, id], margin: -0.0005) else { continue }
                tries.append((aim.angle, id))
            }
        }
        if tries.isEmpty {
            let nudges = level == .champion ? [0, 0.7, -0.7, 1.6, -1.6, 2.6, -2.6] : level == .cafe ? [0, 1.2, -1.2] : [0]
            for angle in ShotFinder.kicks(world, cue: cue, targets: Array(targets.prefix(5))) {
                for n in nudges { tries.append((angle + Angle.degrees(n), nil)) }
            }
        }
        let pace: [Double] = level == .champion ? [0.8, 1.3, 2.0, 2.9] : level == .cafe ? [1.2, 2.2] : [1.8]
        for (angle, id) in tries {
            for speed in pace {
                var shot = Shot(stroke: Stroke(angle: angle, speed: speed))
                shot.nominated = id
                var g = game
                let (report, _) = g.simulate(shot)
                if report.foul != nil { continue }
                var score = worth(g, me: game.turn, report: report)
                if g.turn != game.turn { score += 25 }
                offer(score * 0.8 + safetyTaste * (level == .beginner ? 0.2 : 1), shot)
            }
        }
    }

    /// Nothing legal was found: hit towards the closest ball on, or off a cushion.
    private func lastResort(_ game: Game, _ rng: inout SeededRandom) -> Plan {
        var g = game
        g.bringCueBack()
        let w = g.world()
        let cue = g.position(of: 0) ?? .zero
        let target = g.legalTargets().compactMap { w.ball($0)?.pos }.min { $0.distance(to: cue) < $1.distance(to: cue) } ?? .zero
        let shot = Shot(stroke: Stroke(angle: (target - cue).angle, speed: 2.2))
        return finish(shot, placement: game.inHand == .no ? nil : cue, mode: game.config.mode, &rng)
    }

    private func planBreak(_ game: Game, _ rng: inout SeededRandom) -> Plan {
        let spec = game.spec
        let side = rng.unit() < 0.5 ? -1.0 : 1.0
        var g = game
        let spot = Vec(spec.baulkX - 0.02, side * ([.nineBall, .tenBall].contains(game.config.mode) ? 0.18 : 0.07))
        g.place(spot)
        let cue = g.position(of: 0)!
        let apex = g.balls.filter { $0.id != 0 }.min { $0.pos.x < $1.pos.x }!.pos
        let speed: Double
        switch level {
        case .beginner: speed = 7.6
        case .cafe: speed = 9.0
        case .champion: speed = 10.0
        }
        let stroke = Stroke(angle: (apex - cue).angle, speed: speed, up: 0.05)
        var plan = finish(Shot(stroke: stroke), placement: cue, mode: game.config.mode, &rng)
        // The rack is a big target: nobody misses it.
        plan.shot.stroke.angle = stroke.angle + (plan.shot.stroke.angle - stroke.angle) * 0.4
        plan.shot.stroke.speed = min(plan.shot.stroke.speed, 10.5)
        return plan
    }

    /// With the ball in hand: the spots that leave the easiest pots.
    private func goodPlacements(_ game: Game) -> [Vec?] {
        var base = game
        base.balls.removeAll { $0.id == 0 }
        let world = base.world()
        let sigma = aimError(game.config.mode)
        var spots: [Vec] = []
        if game.inHand == .anywhere {
            let r = world.radius
            for id in game.legalTargets() {
                guard let t = world.ball(id)?.pos else { continue }
                for hole in world.geometry.pockets {
                    let d = (hole.mouth - t).unit
                    let ghost = t - d * (2 * r)
                    for distance in [0.2, 0.38] {
                        for turn in [0.0, 22, -22] {
                            let a = (-d).angle + Angle.degrees(turn)
                            spots.append(ghost + Vec(angle: a, length: distance))
                        }
                    }
                }
            }
        } else {
            for i in 0..<5 {
                for j in -4...4 {
                    if game.config.mode == .snooker {
                        spots.append(Vec(game.spec.baulkX - 0.002 - Double(i) * 0.06, Double(j) * game.spec.dRadius / 4.2))
                    } else {
                        spots.append(Vec(game.spec.baulkX - 0.002 - Double(i) * 0.08, Double(j) * game.spec.halfWidth / 4.8))
                    }
                }
            }
        }
        let ranked = spots.filter { game.canPlace($0) }
            .map { ($0, ShotFinder.bestChance(world, cue: $0, targets: game.legalTargets(), sigma: sigma)) }
            .sorted { $0.1 > $1.1 }
        if ranked.isEmpty {
            var g = game
            g.bringCueBack()
            return [g.position(of: 0)]
        }
        // The beginner does not look for the very best spot.
        let take = level == .beginner ? Array(ranked.dropFirst(min(ranked.count - 1, 4)).prefix(1)) : Array(ranked.prefix(level == .champion ? 3 : 2))
        return take.map { $0.0 }
    }

    // MARK: Carom

    private func planCarom(_ game: Game, _ rng: inout SeededRandom) -> Plan {
        let world = game.world()
        let cueID = game.cueBall
        let cue = world.ball(cueID)!.pos
        let three = game.config.carom == .threeCushion
        let count = level == .champion ? 300 : level == .cafe ? 150 : 70
        let pace: [Double] = three ? [3.4, 4.6, 5.8] : level == .beginner ? [2.6] : [1.6, 2.8, 4.2]
        let twists: [(Double, Double)] = level == .champion ? [(0.15, 0), (0.15, 0.4), (0.15, -0.4), (-0.35, 0)]
            : level == .cafe ? [(0.1, 0), (0.1, 0.35), (0.1, -0.35)] : [(0, 0)]
        // Only angles that meet a ball, plus a sweep for shots that go to the cushion first.
        var angles: [Double] = []
        for id in game.legalTargets() {
            let to = world.ball(id)!.pos - cue
            let half = asin(min(1, 2 * world.radius / to.length))
            let n = count / 4
            for k in 0..<n { angles.append(to.angle + half * (2 * (Double(k) + rng.unit()) / Double(n) - 1) * 0.97) }
        }
        for k in 0..<(count / 2) { angles.append(2 * .pi * (Double(k) + rng.unit()) / Double(count / 2)) }

        func scores(_ stroke: Stroke) -> Bool {
            var w = world
            w.strike(cueID, stroke)
            w.settle()
            let o = ShotOutcome(cue: cueID, events: w.events)
            return o.touched.count == 2 && o.off.isEmpty && (!three || o.cushionsBeforeSecond >= 3)
        }

        var best: (Double, Stroke)?
        let wobble = aimError(.carom)
        for angle in angles {
            for speed in pace {
                for (up, across) in twists {
                    let stroke = Stroke(angle: angle, speed: speed, up: up, across: across)
                    guard scores(stroke) else { continue }
                    // How much of the neighbourhood also scores.
                    var good = 1.0
                    for k in [-2.0, -1, 1, 2] {
                        var near = stroke
                        near.angle += k * wobble * 0.7
                        if scores(near) { good += 1 }
                    }
                    good += (6 - speed) * 0.05
                    if best == nil || good > best!.0 { best = (good, stroke) }
                }
                if let best, best.0 >= 5, level != .champion { break }
            }
        }
        let stroke = best?.1 ?? Stroke(angle: (world.ball(2)!.pos - cue).angle, speed: 2.6)
        return finish(Shot(stroke: stroke), placement: nil, mode: .carom, &rng)
    }
}

/// How hard the cue can hit, from the power bar.
enum Power {
    static func maximum(_ mode: GameMode, isBreak: Bool) -> Double {
        switch mode {
        case .snooker: return 7.0
        case .carom: return 7.0
        default: return isBreak ? 11.4 : 7.4
        }
    }

    static func speed(_ power: Double, mode: GameMode, isBreak: Bool) -> Double {
        0.18 + pow(max(0, min(1, power)), 1.7) * (maximum(mode, isBreak: isBreak) - 0.18)
    }

    static func power(_ speed: Double, mode: GameMode, isBreak: Bool) -> Double {
        pow(max(0, min(1, (speed - 0.18) / (maximum(mode, isBreak: isBreak) - 0.18))), 1 / 1.7)
    }
}
