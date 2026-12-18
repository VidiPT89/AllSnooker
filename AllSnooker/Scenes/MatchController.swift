import SwiftUI
import Observation

/// What is being played on the table.
enum PlayKind: Equatable {
    case match(Game)
    case practice(GameMode)
    case lesson(Lesson)
    case challenge(Int)
    case daily(Int)
}

/// Joins the table, the rules, the rival and the interface. The scene calls `tick` on every frame.
@MainActor
@Observable
final class MatchController {
    enum Phase: Equatable { case aiming, striking, rolling, thinking, decision, replay, finished }

    struct Banner: Equatable, Identifiable {
        let id: Int
        var text: String
        var isFoul: Bool
    }

    enum Effect {
        case strike(at: Vec, angle: Double, strength: Double)
        case cushion(at: Vec, strength: Double)
        case pocket(ball: Int, index: Int)
        case hit(at: Vec, strength: Double)
        case score(Int, at: Vec)
        case confetti
    }

    let kind: PlayKind
    let mode: GameMode
    let settings: SettingsData
    let copy: Copy

    // MARK: State the interface shows

    private(set) var phase = Phase.aiming
    private(set) var game: Game?
    private(set) var run: ClearRun?
    private(set) var attempt = 0
    private(set) var successes = 0
    private(set) var verdict: DrillVerdict?
    private(set) var lessonOver = false
    private(set) var banner: Banner?
    private(set) var resultReady = false
    var power = 0.0
    var up = 0.0 { didSet { if up != oldValue { refreshGuide() } } }
    var across = 0.0 { didSet { if across != oldValue { refreshGuide() } } }
    var pushOn = false
    private(set) var calledBall: Int?
    private(set) var calledPocket: Int?
    /// Balls on the table, for the interface and VoiceOver.
    private(set) var ballsOnTable = 0
    private(set) var canUndo = false
    var isPaused = false

    // MARK: State the scene reads

    @ObservationIgnored private(set) var world: World
    @ObservationIgnored private(set) var previous: [Vec] = []
    /// Part of the next step already gone, from 0 to 1.
    @ObservationIgnored private(set) var blend = 1.0
    @ObservationIgnored private(set) var aim = 0.0
    @ObservationIgnored private(set) var guide = AimPreview()
    @ObservationIgnored private(set) var zone: Drill.Zone?
    @ObservationIgnored private(set) var strikeProgress = 0.0
    /// How far back the cue is, for the drawing.
    @ObservationIgnored private(set) var pull = 0.0
    @ObservationIgnored var effects: [Effect] = []
    @ObservationIgnored private(set) var stepsThisFrame = 0
    @ObservationIgnored private(set) var tableRevision = 0

    @ObservationIgnored private var manualCall = false
    @ObservationIgnored private var accumulator = 0.0
    @ObservationIgnored private var seen = 0
    @ObservationIgnored private var pending: Shot?
    @ObservationIgnored private var before: World
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var bannerCount = 0
    @ObservationIgnored private var bannerQueue: [Banner] = []
    @ObservationIgnored private var bannerTime = 0.0
    @ObservationIgnored private var rivalPlan: Rival.Plan?
    @ObservationIgnored private var rivalClock = 0.0
    @ObservationIgnored private var rivalWait = 0.0
    @ObservationIgnored private var swayClock = 0.0
    @ObservationIgnored private var demoShot = false
    @ObservationIgnored private var layout: Layout?
    @ObservationIgnored private var drill: Drill?
    @ObservationIgnored private var replayShot: Shot?
    @ObservationIgnored private var replayBall: Int?
    @ObservationIgnored private var replayEnd: Double?
    @ObservationIgnored private var afterReplay: (() -> Void)?
    @ObservationIgnored private var shotCount = 0
    /// Balls in hand in the modes without rules.
    @ObservationIgnored private var looseInHand = false

    // MARK: What the app wants to know

    @ObservationIgnored var onShot: ((Game) -> Void)?
    @ObservationIgnored var onMatchOver: ((Game) -> Void)?
    @ObservationIgnored var onRunOver: ((ClearRun) -> Void)?
    @ObservationIgnored var onLessonOver: ((Int) -> Void)?

    init(_ kind: PlayKind, settings: SettingsData) {
        self.kind = kind
        self.settings = settings
        copy = Copy(language: settings.language)
        switch kind {
        case .match(let g):
            mode = g.config.mode
            game = g
            world = g.world()
        case .practice(let m):
            mode = m
            world = MatchController.practiceWorld(m, settings.cloth)
        case .lesson(let lesson):
            mode = .nineBall
            let d = Drill.make(lesson, attempt: 0)
            drill = d
            world = d.world()
            zone = d.zone
        case .challenge(let index):
            let l = Challenges.layout(index)
            layout = l
            run = ClearRun(l)
            mode = MatchController.mode(for: l.table)
            world = l.world()
        case .daily(let key):
            let l = Daily.layout(key)
            layout = l
            run = ClearRun(l)
            mode = MatchController.mode(for: l.table)
            world = l.world()
        }
        before = world
        previous = world.balls.map(\.pos)
        ballsOnTable = world.balls.filter { $0.state == .table }.count
        aim = defaultAim()
        refreshGuide()
    }

    /// Starts the first turn, once the table is on screen.
    func begin() {
        guard generation == 0 else { return }
        beginTurn()
    }

    /// Puzzles use numbered balls on any table.
    private static func mode(for table: TableKind) -> GameMode { table == .carom ? .carom : .nineBall }

    private static func practiceWorld(_ mode: GameMode, _ cloth: ClothSpeed) -> World {
        var c = MatchConfig()
        c.mode = mode
        c.cloth = cloth
        c.reds = 6
        return Game(c).world()
    }

    // MARK: Who plays

    var cueBall: Int { game?.cueBall ?? 0 }

    var rival: Rival? {
        guard case .rival(let id, let level) = game?.config.opponent else { return nil }
        return Rival(id: id, level: level)
    }

    /// The rival that plays now, if it is not a person's turn.
    private var automatic: Rival? {
        guard let game else { return nil }
        #if DEBUG
        if game.turn == 0 || rival == nil { return MatchController.autopilot }
        #endif
        return game.turn == 1 ? rival : nil
    }

    var isRivalTurn: Bool { automatic != nil }
    #if DEBUG
    /// Debug builds only: the app also plays for the person, to try whole matches on screen.
    static var autopilot: Rival?
    static var haste = 1.0
    #endif
    var isBreak: Bool { game?.isBreak ?? (world.balls.count > 14) }
    var canAct: Bool { phase == .aiming && !isPaused && !isRivalTurn && !demoShot && verdict == nil }

    var canPlaceCue: Bool {
        guard canAct else { return false }
        if let game { return game.inHand != .no }
        if case .practice = kind { return true }
        return looseInHand
    }

    func name(_ player: Int) -> String {
        if let rival { return player == 0 ? copy[.you] : copy.name(rival.id) }
        let own = (player == 0 ? settings.playerOne : settings.playerTwo).trimmingCharacters(in: .whitespaces)
        return own.isEmpty ? copy[player == 0 ? .player1 : .player2] : own
    }

    var needsCall: Bool { game?.needsCall ?? false }
    var nominates: Bool {
        guard let game, mode == .snooker else { return false }
        return game.on == .colour || game.freeBall
    }

    /// The balls that may be hit first now, for the highlight.
    var targets: [Int] { game?.legalTargets() ?? [] }

    // MARK: Turns

    private func beginTurn() {
        generation += 1
        pending = nil
        power = 0
        pull = 0
        strikeProgress = 0
        manualCall = false
        calledBall = nil
        calledPocket = nil
        pushOn = false
        up = 0
        across = 0
        guard let g = game else {
            phase = .aiming
            aim = defaultAim()
            refreshGuide()
            return
        }
        if g.matchWinner != nil || g.frameWinner != nil {
            phase = .finished
            resultReady = true
            return
        }
        if g.decision != nil {
            if let rival = automatic {
                rivalDecides(rival, g)
            } else {
                phase = .decision
            }
            return
        }
        aim = defaultAim()
        if let rival = automatic {
            phase = .thinking
            think(rival, g)
        } else {
            phase = .aiming
            announceTurn()
        }
        refreshGuide()
    }

    private func announceTurn() {
        guard let g = game, g.inHand != .no, !g.isBreak else { return }
        show(copy[.placeHint], foul: false)
    }

    private func rivalDecides(_ rival: Rival, _ g: Game) {
        phase = .thinking
        let token = generation
        Task { [weak self] in
            let choice = await Task.detached(priority: .userInitiated) { rival.decide(g) }.value
            try? await Task.sleep(for: .seconds(1.3))
            guard let self, token == self.generation else { return }
            let racks = g.decision == .weakBreak || g.decision == .blackOnBreak
            let key: L = choice == .play ? .rivalPlays : choice == .passBack ? .rivalPassesBack : racks ? .rivalRacks : .rivalReplaces
            self.show(self.copy(key, self.copy.name(rival.id)), foul: false)
            self.decide(choice)
        }
    }

    func decide(_ choice: DecisionChoice) {
        game?.decide(choice)
        syncWorld()
        if let game { onShot?(game) }
        beginTurn()
    }

    private func think(_ rival: Rival, _ g: Game) {
        let token = generation
        rivalPlan = nil
        rivalClock = 0
        shotCount += 1
        var rng = SeededRandom(seed: g.config.seed &+ UInt64(shotCount) &* 7 &+ UInt64(g.stats[1].shots) &* 131)
        rivalWait = rng.range(1.2, 2.3)
        let seed = rng.next()
        Task { [weak self] in
            let plan = await Task.detached(priority: .userInitiated) { rival.plan(g, seed: seed) }.value
            guard let self, token == self.generation else { return }
            self.rivalPlan = plan
        }
    }

    /// Towards the closest ball that may be hit, so that the cue never points to nothing.
    private func defaultAim() -> Double {
        guard let cue = world.ball(cueBall)?.pos else { return 0 }
        var ids = targets
        if ids.isEmpty { ids = world.balls.filter { $0.id != cueBall && $0.state == .table }.map(\.id) }
        if let drill, case .lesson = kind { ids = [Drill.target].filter { _ in drill.balls.count > 1 } }
        guard let target = ids.compactMap({ world.ball($0)?.pos }).min(by: { $0.distance(to: cue) < $1.distance(to: cue) }) else { return 0 }
        return (target - cue).angle
    }

    // MARK: Aiming

    func turnAim(by delta: Double) {
        guard canAct else { return }
        aim = Angle.wrap(aim + delta)
        refreshGuide()
    }

    func aimAt(_ p: Vec) {
        guard canAct, let cue = world.ball(cueBall)?.pos, p.distance(to: cue) > 0.02 else { return }
        aim = (p - cue).angle
        refreshGuide()
    }

    /// Balls VoiceOver can aim at, one action for each.
    var aimChoices: [Int] {
        let ids = targets.isEmpty ? world.balls.filter { $0.id != cueBall && $0.state == .table }.map(\.id) : targets
        return Array(ids.prefix(8))
    }

    /// Aims at a ball without the fingers: on the line of its easiest pot, or at its centre when it has none.
    func aim(atBall id: Int) {
        guard canAct, let cue = world.ball(cueBall)?.pos, let ball = world.ball(id) else { return }
        let line = ShotFinder.direct(world, cue: cue, cueID: cueBall, targets: [id])
            .max { ShotFinder.chance($0, in: world, sigma: 0.006) < ShotFinder.chance($1, in: world, sigma: 0.006) }
        aim = line?.angle ?? (ball.pos - cue).angle
        if needsCall || nominates {
            calledBall = id
            calledPocket = needsCall ? line?.pocket : nil
            manualCall = true
        }
        refreshGuide()
    }

    /// A tap on the table: names a ball or a pocket when the rules ask for it, or aims there.
    func tap(_ p: Vec) {
        guard canAct else { return }
        if needsCall, let hole = world.geometry.pockets.first(where: { $0.centre.distance(to: p) < $0.radius * 1.9 }) {
            calledPocket = hole.index
            manualCall = true
            SoundEngine.shared.play(.tick)
            Haptics.shared.play(.selection)
            return
        }
        if let ball = world.balls.filter({ $0.state == .table && $0.id != cueBall })
            .min(by: { $0.pos.distance(to: p) < $1.pos.distance(to: p) }), ball.pos.distance(to: p) < world.radius * 2.2 {
            if (needsCall || nominates) && targets.contains(ball.id) {
                calledBall = ball.id
                manualCall = true
                SoundEngine.shared.play(.tick)
                Haptics.shared.play(.selection)
            }
            aimAt(ball.pos)
            return
        }
        aimAt(p)
    }

    func stroke(power: Double) -> Stroke {
        Stroke(angle: aim, speed: Power.speed(power, mode: mode, isBreak: isBreak), up: up, across: across)
    }

    func refreshGuide() {
        guard phase == .aiming, world.isOnTable(cueBall) else {
            guide = AimPreview()
            return
        }
        guard settings.aimLine != .off else {
            guide = AimPreview()
            return
        }
        var s = stroke(power: max(power, 0.45))
        s.speed = max(s.speed, 1.6)
        guide = AimPreview.of(world, cue: cueBall, stroke: s, reach: settings.aimLine == .long ? 0.42 : 0.14)
        if settings.aimLine == .short, guide.cuePath.count > 2 { guide.cuePath = Array(guide.cuePath.prefix(2)) }
        if !manualCall && (needsCall || nominates) {
            let target = guide.target.flatMap { targets.contains($0) ? $0 : nil }
            if calledBall != target { calledBall = target }
            let pocket = needsCall && target != nil ? guide.pocket : nil
            if calledPocket != pocket { calledPocket = pocket }
        }
    }

    // MARK: Moving balls by hand

    /// Whether the finger at `p` picks a ball, and which.
    func movableBall(at p: Vec) -> Int? {
        guard canAct else { return nil }
        if case .practice = kind {
            return world.balls.filter { $0.state == .table }.min { $0.pos.distance(to: p) < $1.pos.distance(to: p) }
                .flatMap { $0.pos.distance(to: p) < world.radius * 2 ? $0.id : nil }
        }
        guard canPlaceCue, let cue = world.ball(0), cue.pos.distance(to: p) < world.radius * 3 else { return nil }
        return 0
    }

    func isAllowed(_ id: Int, at p: Vec) -> Bool {
        if let game, id == 0 { return game.canPlace(p) }
        return world.isFree(p, ignoring: [id])
    }

    /// Moves a ball with the finger. It snaps to the closest valid point.
    func move(_ id: Int, to p: Vec) {
        // A finger can still be on the white when another one releases the shot.
        guard canAct, let i = world.index(of: id) else { return }
        let target: Vec
        if var g = game, id == 0 {
            g.place(p)
            target = g.position(of: 0) ?? p
            game = g
        } else {
            let r = world.radius
            let inside = Vec(max(-world.spec.halfLength + r, min(world.spec.halfLength - r, p.x)),
                             max(-world.spec.halfWidth + r, min(world.spec.halfWidth - r, p.y)))
            guard isAllowed(id, at: inside) else { return }
            target = inside
        }
        world.balls[i].pos = target
        previous[i] = target
        refreshGuide()
    }

    // MARK: Shot

    /// Releases the cue. Below a minimum pull, nothing happens.
    func release() {
        let p = power
        guard canAct, p > 0.03 else {
            power = 0
            return
        }
        var shot = Shot(stroke: stroke(power: p))
        shot.calledBall = calledBall
        shot.calledPocket = calledPocket
        shot.nominated = nominates ? calledBall : nil
        shot.isPush = pushOn && (game?.pushAvailable ?? false)
        strike(shot, pull: p)
    }

    private func strike(_ shot: Shot, pull p: Double) {
        pending = shot
        Haptics.shared.prepare()
        pull = p
        strikeProgress = 0
        phase = .striking
        guide = AimPreview()
    }

    private func launch() {
        guard let shot = pending else { return }
        before = world
        canUndo = true
        seen = 0
        accumulator = 0
        blend = 1
        world.strike(cueBall, shot.stroke)
        phase = .rolling
        let strength = min(1, shot.stroke.speed / 8)
        SoundEngine.shared.play(shot.stroke.isMiscue ? .miscue : .strike(strength))
        Haptics.shared.play(strength > 0.6 ? .heavy : .impact(strength))
        if let cue = before.ball(cueBall)?.pos { effects.append(.strike(at: cue, angle: shot.stroke.angle, strength: strength)) }
    }

    // MARK: Time

    func tick(_ frame: Double) {
        #if DEBUG
        let dt = frame * MatchController.haste
        #else
        let dt = frame
        #endif
        stepsThisFrame = 0
        advanceBanner(dt)
        guard !isPaused else { return }
        switch phase {
        case .thinking: tickRival(dt)
        case .striking:
            strikeProgress += dt / 0.11
            if strikeProgress >= 1 { launch() }
        case .rolling: roll(dt)
        case .replay: rollReplay(dt)
        case .aiming where demoShot: tickRival(dt)
        case .aiming:
            // The cue follows the bar with a little weight.
            pull += (power - pull) * min(1, dt * 22)
        default: break
        }
    }

    private func advance(_ seconds: Double) {
        accumulator += min(seconds, 0.8)
        while accumulator >= World.dt {
            accumulator -= World.dt
            for i in world.balls.indices { previous[i] = world.balls[i].pos }
            world.step()
            stepsThisFrame += 1
        }
        blend = accumulator / World.dt
        playEvents()
        let speed = world.balls.reduce(0) { $0 + $1.vel.length }
        SoundEngine.shared.roll(speed)
    }

    private func roll(_ dt: Double) {
        // The last, slow metres go a little faster than life.
        let hurry = world.time > 6 ? min(1.9, 1 + (world.time - 6) * 0.2) : 1
        advance(dt * hurry)
        if !world.isMoving || world.time > 28 { finishShot() }
    }

    private func playEvents() {
        while seen < world.events.count {
            let item = world.events[seen]
            seen += 1
            switch item {
            case .balls(_, _, let speed, let at):
                let k = min(1, speed / 5)
                if k > 0.004 { SoundEngine.shared.play(.balls(k)) }
                if k > 0.22 { effects.append(.hit(at: at, strength: k)) }
                if k > 0.1 { Haptics.shared.play(.impact(k * 0.7)) }
            case .cushion(_, let speed, let at, _):
                let k = min(1, speed / 5)
                if k > 0.01 { SoundEngine.shared.play(.cushion(k)) }
                effects.append(.cushion(at: at, strength: k))
            case .pocket(let id, let pocket, let speed):
                SoundEngine.shared.play(.pocket(min(1, speed / 4)))
                SoundEngine.shared.play(.tray)
                Haptics.shared.play(.medium)
                effects.append(.pocket(ball: id, index: pocket))
                ballsOnTable = world.balls.filter { $0.state == .table }.count
            case .off:
                SoundEngine.shared.play(.whoosh)
            }
        }
    }

    // MARK: After the shot

    private func finishShot() {
        guard let shot = pending else { return }
        SoundEngine.shared.roll(0)
        for i in world.balls.indices { previous[i] = world.balls[i].pos }
        blend = 1
        let o = ShotOutcome(cue: cueBall, events: world.events, final: world)
        if game != nil {
            finishMatchShot(shot, o)
        } else if demoShot {
            demoShot = false
            verdict = nil
            loadDrill()
            beginTurn()
        } else {
            finishLooseShot(o)
        }
    }

    private func finishMatchShot(_ shot: Shot, _ o: ShotOutcome) {
        let player = game!.turn
        let oldRun = game!.run
        let opening = game!.isBreak
        let report = game!.play(shot, outcome: o, world: world)
        let g = game!
        for notice in report.notices { show(text(notice), foul: isBad(notice)) }
        if report.foul != nil {
            SoundEngine.shared.play(.foul)
            Haptics.shared.play(.warning)
        } else if report.points > 0 || (report.keepsTurn && !o.potted.isEmpty) {
            SoundEngine.shared.play(.score)
        }
        onShot?(g)
        if report.points > 0 && report.foul == nil {
            let spot = o.potted.last { $0.ball != 0 }.map { world.geometry.pockets[$0.pocket].mouth } ?? world.ball(cueBall)?.pos
            if let spot { effects.append(.score(report.points, at: spot)) }
        }

        let pots = o.potted.map(\.ball).filter { $0 != 0 }
        let won = report.frameWinner == player
        // The replay of a win follows the ball that won it.
        let potted = (won ? pots.first { $0 == decider } : nil) ?? pots.first
        let wins = won && potted != nil
        let half = mode == .snooker && oldRun < 50 && g.stats[player].bestRun >= 50 && report.points > 0
        let fancy = report.foul == nil && potted != nil && shot.stroke.speed > 0.5 && !opening && (report.keepsTurn || won)
            && ((o.bankCount[potted!] ?? 0) >= 2 || (o.combined.contains(potted!) && o.firstContact != potted))
        if fancy || half { show(copy[.greatShot], foul: false) }
        let next: () -> Void = { [weak self] in
            guard let self else { return }
            self.syncWorld()
            if report.frameWinner != nil {
                let mine = report.frameWinner == 0 || self.rival == nil
                SoundEngine.shared.play(mine ? .win : .lose)
                Haptics.shared.play(mine ? .success : .warning)
                if mine { self.effects.append(.confetti) }
                if report.matchWinner != nil { self.onMatchOver?(self.game!) }
            }
            self.beginTurn()
        }
        if settings.replays && (wins || fancy || half) && !UIAccessibility.isReduceMotionEnabled {
            startReplay(shot, ball: potted!, then: next)
        } else {
            next()
        }
    }

    /// The ball that ends a frame.
    private var decider: Int {
        switch mode {
        case .nineBall: return 9
        case .tenBall: return 10
        case .snooker: return Snooker.ball(value: 7)
        default: return 8
        }
    }

    private func finishLooseShot(_ o: ShotOutcome) {
        if o.cuePotted || o.off.contains(0) {
            show(copy[.foulCuePotted], foul: true)
            SoundEngine.shared.play(.foul)
        }
        switch kind {
        case .lesson:
            guard let drill else { return }
            let v = drill.judge(o, final: world)
            verdict = v
            phase = .aiming
            if v == .success {
                successes += 1
                SoundEngine.shared.play(.score)
                Haptics.shared.play(.success)
                effects.append(.confetti)
            } else {
                Haptics.shared.play(.warning)
            }
        case .challenge, .daily:
            run?.apply(o)
            bringCueBack()
            guard let run else { return }
            if run.status == .playing {
                beginTurn()
            } else {
                phase = .finished
                resultReady = true
                SoundEngine.shared.play(run.status == .cleared ? .win : .lose)
                Haptics.shared.play(run.status == .cleared ? .success : .warning)
                if run.status == .cleared { effects.append(.confetti) }
                onRunOver?(run)
            }
        default:
            bringCueBack()
            beginTurn()
        }
    }

    /// After a scratch without rules, the white comes back behind the line.
    private func bringCueBack() {
        looseInHand = false
        if let i = world.index(of: 0), world.balls[i].state != .table {
            var p = Vec(world.spec.baulkX - 0.05, 0)
            var k = 0
            while !world.isFree(p, ignoring: [0]) && k < 40 {
                k += 1
                p.y = Double(k % 2 == 0 ? k : -k) * world.radius * 0.6
            }
            world.balls[i] = Ball(id: 0, pos: p)
            previous[i] = p
            looseInHand = true
            tableRevision += 1
        }
        for i in world.balls.indices { world.balls[i].side = 0 }
        ballsOnTable = world.balls.filter { $0.state == .table }.count
    }

    private func syncWorld() {
        guard let game else { return }
        world = game.world()
        previous = world.balls.map(\.pos)
        blend = 1
        tableRevision += 1
        ballsOnTable = world.balls.count
    }

    // MARK: Replay

    private func startReplay(_ shot: Shot, ball: Int, then next: @escaping () -> Void) {
        afterReplay = next
        replayShot = shot
        replayBall = ball
        replayEnd = nil
        world = before
        previous = world.balls.map(\.pos)
        tableRevision += 1
        world.strike(cueBall, shot.stroke)
        seen = 0
        accumulator = 0
        phase = .replay
    }

    private func rollReplay(_ dt: Double) {
        advance(dt * 0.42)
        if replayEnd == nil, let ball = replayBall, !world.isOnTable(ball) { replayEnd = 0.9 }
        if let left = replayEnd {
            replayEnd = left - dt
            if left - dt <= 0 { endReplay() }
        }
        if phase == .replay && !world.isMoving { endReplay() }
    }

    func endReplay() {
        guard phase == .replay, let next = afterReplay else { return }
        afterReplay = nil
        SoundEngine.shared.roll(0)
        next()
    }

    // MARK: Rival at the table

    private func tickRival(_ dt: Double) {
        rivalClock += dt
        swayClock += dt
        guard let plan = rivalPlan else {
            aim += sin(swayClock * 1.7) * dt * 0.05
            return
        }
        if let spot = plan.placement, let i = world.index(of: 0), world.balls[i].pos.distance(to: spot) > 0.002 {
            let p = world.balls[i].pos
            world.balls[i].pos = p + (spot - p) * min(1, dt * 6)
            previous[i] = world.balls[i].pos
            if world.balls[i].pos.distance(to: spot) <= 0.002 {
                game?.place(spot)
                world.balls[i].pos = game?.position(of: 0) ?? spot
            }
            rivalClock = min(rivalClock, rivalWait * 0.6)
        }
        let goal = plan.shot.stroke.angle
        let left = Angle.wrap(goal - aim)
        let settle = rivalClock > rivalWait
        aim += left * min(1, dt * (settle ? 9 : 3.2))
        let p = Power.power(plan.shot.stroke.speed, mode: mode, isBreak: isBreak)
        if !settle {
            // Feathering: the cue goes back and forth before the shot.
            pull = max(0, 0.12 + 0.10 * sin(swayClock * 7))
            aim += sin(swayClock * 3.1) * dt * 0.012
        } else {
            let t = min(1, (rivalClock - rivalWait) / 0.5)
            pull = 0.12 + (p - 0.12) * t * t * (3 - 2 * t)
            if power != pull { power = pull }
            if t >= 1 && abs(left) < 0.0006 {
                aim = goal
                var shot = plan.shot
                if !nominates { shot.nominated = nil }
                calledBall = needsCall || nominates ? shot.calledBall ?? shot.nominated : nil
                calledPocket = needsCall ? shot.calledPocket : nil
                strike(shot, pull: p)
                rivalPlan = nil
            } else if t >= 1 {
                aim += left * 0.5
            }
        }
    }

    // MARK: Academy

    /// The app plays the shot of the lesson, without counting it.
    func showMe() {
        guard canAct, let drill else { return }
        let token = generation
        demoShot = true
        rivalPlan = nil
        rivalClock = 0
        rivalWait = 0.9
        guide = AimPreview()
        Task { [weak self] in
            let stroke = await Task.detached(priority: .userInitiated) { Drill.solution(drill) }.value
            guard let self, token == self.generation, self.demoShot else { return }
            guard let stroke else {
                self.demoShot = false
                return
            }
            self.rivalPlan = Rival.Plan(placement: nil, shot: Shot(stroke: stroke))
            self.up = stroke.up
            self.across = stroke.across
        }
    }


    func nextAttempt() {
        guard verdict != nil, case .lesson(let lesson) = kind else { return }
        verdict = nil
        if attempt + 1 >= Lesson.attempts {
            lessonOver = true
            phase = .finished
            resultReady = true
            SoundEngine.shared.play(successes > 0 ? .win : .lose)
            onLessonOver?(successes)
            return
        }
        attempt += 1
        drill = Drill.make(lesson, attempt: attempt)
        loadDrill()
        beginTurn()
    }

    private func loadDrill() {
        guard let drill else { return }
        world = drill.world()
        zone = drill.zone
        previous = world.balls.map(\.pos)
        blend = 1
        tableRevision += 1
        ballsOnTable = world.balls.count
    }

    // MARK: Practice

    func undo() {
        guard canAct, canUndo, game == nil else { return }
        world = before
        for i in world.balls.indices {
            world.balls[i].vel = .zero
            world.balls[i].moving = false
        }
        previous = world.balls.map(\.pos)
        tableRevision += 1
        ballsOnTable = world.balls.filter { $0.state == .table }.count
        canUndo = false
        refreshGuide()
    }

    func resetPractice() {
        guard canAct, case .practice(let m) = kind else { return }
        world = MatchController.practiceWorld(m, settings.cloth)
        previous = world.balls.map(\.pos)
        tableRevision += 1
        ballsOnTable = world.balls.count
        canUndo = false
        beginTurn()
    }

    // MARK: Match control

    func nextFrame() {
        guard game?.frameWinner != nil else { return }
        resultReady = false
        game?.nextFrame()
        syncWorld()
        if let game { onShot?(game) }
        beginTurn()
    }

    func concede() {
        guard var g = game else { return }
        _ = g.concede(rival == nil ? g.turn : 0)
        game = g
        generation += 1
        phase = .finished
        resultReady = true
        SoundEngine.shared.roll(0)
        SoundEngine.shared.play(.lose)
        onMatchOver?(g)
    }

    /// Stops everything that could still act on this match.
    func close() {
        generation += 1
        isPaused = true
        SoundEngine.shared.roll(0)
    }

    // MARK: Messages

    private func show(_ text: String, foul: Bool) {
        bannerCount += 1
        bannerQueue.append(Banner(id: bannerCount, text: text, isFoul: foul))
        if banner == nil { nextBanner() }
    }

    private func nextBanner() {
        bannerTime = 0
        let next = bannerQueue.isEmpty ? nil : bannerQueue.removeFirst()
        withAnimation(Motion.surface) { banner = next }
        if let next { UIAccessibility.post(notification: .announcement, argument: next.text) }
    }

    private func advanceBanner(_ dt: Double) {
        guard banner != nil else { return }
        bannerTime += dt
        if bannerTime > (bannerQueue.isEmpty ? 2.0 : 1.2) { nextBanner() }
    }

    private func isBad(_ n: Notice) -> Bool {
        switch n {
        case .foul, .threeFouls, .blackTooSoon, .blackWrongPocket, .warnTwoFouls, .miss: return true
        default: return false
        }
    }

    private func text(_ n: Notice) -> String {
        switch n {
        case .foul(let kind, let points):
            return points > 0 ? copy(.foulPoints, copy.foul(kind), points) : copy.foul(kind)
        case .groups(let player, let group): return copy(.groupsTo, name(player), copy.name(group, mode))
        case .twoShots: return copy[.twoShots]
        case .freeShot: return copy[.freeShot]
        case .freeBall: return copy[.freeBall]
        case .miss: return copy[.missCalled]
        case .ballInHand: return copy[.ballInHand]
        case .respottedBlack: return copy[.respottedBlack]
        case .threeFouls: return copy[.threeFouls]
        case .warnTwoFouls: return copy[.warnTwoFouls]
        case .blackTooSoon: return copy[.blackTooSoon]
        case .blackWrongPocket: return copy[.blackWrongPocket]
        case .pushOut: return copy[.pushOutNotice]
        case .notAsCalled: return copy[.notAsCalled]
        case .weakBreak: return copy[.weakBreakNotice]
        case .respottedTen: return copy[.respottedTen]
        case .onBlack: return copy[.onBlackNotice]
        }
    }
}
